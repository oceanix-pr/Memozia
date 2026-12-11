import AVFoundation
import Foundation
import SwiftData
import Testing
@testable import Memozia

@Suite(.serialized)
@MainActor
struct RecordingFinalizationTests {
    private enum ExpectedFailure: Error { case preparation }
    enum FirstOutcome: CaseIterable { case succeeds, mixFails, reportFails }

    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(20))
        while !condition(), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(condition())
    }

    private func context() throws -> ModelContext {
        let schema = Schema([AudioRecording.self, TranscriptSegment.self, LLMConfig.self, QuickNote.self])
        let container = try ModelContainer(for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        return ModelContext(container)
    }

    private func withStorage(_ body: () async throws -> Void) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("RecordingOverlap-\(UUID())")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        AudioRecording.setRuntimeStorageOverride(root)
        defer {
            AudioRecording.setRuntimeStorageOverride(nil)
            try? FileManager.default.removeItem(at: root)
        }
        try await body()
    }

    private func tone(at url: URL, seconds: Double = 0.25) throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 24_000, channels: 1))
        let file = try AVAudioFile(forWriting: url, settings: #require(MicCaptureService.fileSettings(for: format)))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: UInt32(24_000 * seconds)))
        buffer.frameLength = buffer.frameCapacity
        let samples = try #require(buffer.floatChannelData)[0]
        for frame in 0..<Int(buffer.frameLength) {
            samples[frame] = 0.2 * sin(Float(frame) * 2 * .pi * 700 / 24_000)
        }
        try file.write(from: buffer)
    }

    private func captured(source: RecordingSource = .microphone, playable: Bool = true,
                          report: RecordingCaptureReport = RecordingCaptureReport(),
                          seconds: Double = 0.25, echoReductionEnabled: Bool = false) throws -> CapturedSegments {
        let name = try #require(AudioRecording.createUniqueFolder(from: Date()))
        let folder = AudioRecording.resolveFolderURL(forFolderName: name)
        let mic = folder.appendingPathComponent("sample_mic_tmp_0001.caf")
        let system = folder.appendingPathComponent("sample_sys_tmp_0001.caf")
        let urls = source == .systemAudio ? [system] : source == .mixed ? [mic, system] : [mic]
        for url in urls {
            if playable { try tone(at: url, seconds: seconds) }
            else { try Data(repeating: 1, count: 8_193).write(to: url) }
        }
        return CapturedSegments(micURLs: source == .systemAudio ? [] : [mic],
            sysURLs: source == .microphone ? [] : [system], finalURL: folder.appendingPathComponent("sample.m4a"),
            micFormatChanged: false, source: source, report: report, echoReductionEnabled: echoReductionEnabled)
    }

    @Test("旧录音等待混音时，下一条仍可进入启动流程")
    func startIsAllowedDuringFinalization() async throws {
        try await withStorage {
            var pending: CheckedContinuation<Void, Never>?
            let recorder = MeetingRecorderService(prepareForRecording: {
                await withCheckedContinuation { pending = $0 }
                throw ExpectedFailure.preparation
            })
            let session = recorder.beginFinalization(try captured())
            defer { recorder.finishFinalization(session); pending?.resume() }
            let vm = RecordingViewModel(meetingRecorder: recorder)
            let context = try context()
            vm.startMeetingRecording(config: RecordingConfig(source: .microphone), context: context)
            try await waitUntil { pending != nil }
            #expect(vm.isMeetingRecordingStarting && vm.isMergingAudio)
            #expect(!vm.showError)
            #expect(recorder.activeRecordingFolderNames.contains(session.folderURL.lastPathComponent))
            pending?.resume()
            pending = nil
            try await waitUntil { !vm.isMeetingRecordingStarting }
            #expect(recorder.isMerging, "新录音启动失败不能撤销旧会话的收尾登记")
        }
    }

    @Test("退出开始后拒绝新录音，并阻止权限准备中的旧启动继续创建采集资源")
    func terminationInvalidatesPendingStartup() async throws {
        var pending: CheckedContinuation<Void, Never>?
        let recorder = MeetingRecorderService(prepareForRecording: {
            await withCheckedContinuation { pending = $0 }
        })
        let startup = Task { try await recorder.startRecording(config: RecordingConfig(source: .microphone)) }
        try await waitUntil { pending != nil }
        recorder.stopAcceptingRecordingRequests()
        pending?.resume()
        pending = nil
        await #expect(throws: CancellationError.self) { try await startup.value }
        await #expect(throws: CancellationError.self) {
            try await recorder.startRecording(config: RecordingConfig(source: .microphone))
        }
        #expect(!recorder.isStarting && !recorder.hasCaptureResources)
        #expect(recorder.activeRecordingFolderNames.isEmpty)
    }

    @Test("同一会话重复等待复用导出，扫描保护一直持续到保存结束")
    func mergeIsCoalescedAndMarkerSurvivesExport() async throws {
        try await withStorage {
            let recorder = MeetingRecorderService(prepareForRecording: {})
            let captured = try captured(source: .mixed)
            let session = recorder.beginFinalization(captured)
            #expect(recorder.beginFinalization(captured) === session)
            #expect(recorder.finalizationSessions.count == 1)
            let first = Task { await session.merge() }
            let second = Task { await session.merge() }
            #expect(await first.value == captured.finalURL)
            #expect(await second.value == captured.finalURL)
            #expect(await session.merge() == captured.finalURL)
            #expect(session.recordingCaptureReport.isEmpty)
            #expect(session.mergePhase == .saving)
            #expect(recorder.isMerging && recorder.hasResourcesPreventingUpdate)
            #expect(FileSyncService.mergeMarkerHoldsRecovery(at: session.folderURL))
            recorder.finishFinalization(session)
            #expect(!recorder.isMerging)
            #expect(!FileSyncService.mergeMarkerHoldsRecovery(at: session.folderURL))
        }
    }

    @Test("停止先于轮转回调返回时，已写入的新分片仍进入原会话并参与导出")
    func frozenSnapshotIncludesWrittenRotationBeforeItsCallbackReturns() async throws {
        try await withStorage {
            let name = try #require(AudioRecording.createUniqueFolder(from: Date()))
            let folder = AudioRecording.resolveFolderURL(forFolderName: name)
            let first = folder.appendingPathComponent("sample_sys_tmp_0001.wav")
            let rotating = folder.appendingPathComponent("sample_sys_tmp_0002.wav")
            try tone(at: first)
            try tone(at: rotating)
            let timeline = RecordingSegmentTimelineStore()
            timeline.noteWrite(to: first, hostTime: ProcessInfo.processInfo.systemUptime, frames: 6_000)
            timeline.noteWrite(to: rotating, hostTime: ProcessInfo.processInfo.systemUptime + 1, frames: 6_000)
            #expect(timeline.recordedFileNames == [first.lastPathComponent, rotating.lastPathComponent])
            try JSONEncoder().encode(RecordingSegmentTimeline(
                starts: [first.lastPathComponent: 0, rotating.lastPathComponent: 1], end: 1.25)).write(
                to: folder.appendingPathComponent(RecordingSegmentTimeline.fileName), options: .atomic)
            let captured = CapturedSegments(micURLs: [], sysURLs: [first],
                finalURL: folder.appendingPathComponent("sample.m4a"), micFormatChanged: false,
                source: .systemAudio, recordedFileNames: timeline.recordedFileNames)
            let result = await MeetingRecorderService(prepareForRecording: {}).mergeCapturedSegments(captured)
            let output = try #require(result.url)
            #expect(abs(try await AudioConverter.getDuration(of: output) - 1.25) < 0.1)
            let file = try AVAudioFile(forReading: output)
            file.framePosition = Int64(file.processingFormat.sampleRate * 1.05)
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 128))
            try file.read(into: buffer)
            let samples = try #require(buffer.floatChannelData)[0]
            #expect((0..<Int(buffer.frameLength)).contains { abs(samples[$0]) > 0.05 }, "新片声音不能因迟到轮转回调而遗漏")
            #expect(result.report.isEmpty)
        }
    }

    @Test("多条后台录音乱序完成或失败时，文件、报告、索引和当前采集互不覆盖", arguments: FirstOutcome.allCases)
    func overlappingFinalizationsSaveIndependently(outcome: FirstOutcome) async throws {
        try await withStorage {
            let recorder = MeetingRecorderService(prepareForRecording: {})
            var pending: [UUID: CheckedContinuation<Void, Never>] = [:]
            let vm = RecordingViewModel(meetingRecorder: recorder, finalizeAudio: { session in
                await withCheckedContinuation { pending[session.id] = $0 }
                return await session.merge()
            })
            let context = try context()
            let firstFails = outcome == .mixFails
            let first = recorder.beginFinalization(try captured(playable: !firstFails,
                report: RecordingCaptureReport(issues: [.captureWarning])))
            let second = recorder.beginFinalization(try captured(source: .systemAudio))
            if outcome == .reportFails {
                try FileManager.default.createDirectory(
                    at: first.folderURL.appendingPathComponent(RecordingCaptureReportStore.fileName),
                    withIntermediateDirectories: false)
            }
            let firstTask = Task { await vm.finishStoppedRecording(first, context: context) }
            let secondTask = Task { await vm.finishStoppedRecording(second, context: context) }
            defer { for continuation in pending.values { continuation.resume() } }
            try await waitUntil { pending.count == 2 }

            // 模拟第三条当前采集；离线测试不打开设备。真实引擎交错由下方运行时用例覆盖。
            recorder.isRecording = true
            recorder.elapsedSeconds = 17
            recorder.lastError = "current capture warning"
            vm.liveRecordingWarning = "current capture banner"
            var warnings = 0
            var statuses = 0
            var diskStops = 0
            recorder.onRecordingWarning = { _ in warnings += 1 }
            recorder.onRecordingStatus = { _ in statuses += 1 }
            recorder.onRequestStopForDiskPressure = { diskStops += 1 }
            let chosen = AudioRecording(fileName: "User selection", fileExtension: "m4a", storedFileName: "chosen.m4a")
            context.insert(chosen)
            try context.save()
            vm.selectedRecording = chosen

            pending.removeValue(forKey: second.id)?.resume()
            await secondTask.value
            #expect(vm.isMergingAudio && recorder.finalizationSessions.count == 1)
            #expect(recorder.activeRecordingFolderNames == [first.folderURL.lastPathComponent])
            #expect(FileSyncService.mergeMarkerHoldsRecovery(at: first.folderURL))
            #expect(!FileSyncService.mergeMarkerHoldsRecovery(at: second.folderURL))
            #expect(try RecordingCaptureReportStore.load(in: second.folderURL) == nil)
            #expect(vm.recordingFeedback?.folderName == second.folderURL.lastPathComponent)

            pending.removeValue(forKey: first.id)?.resume()
            await firstTask.value
            #expect(!vm.isMergingAudio && recorder.finalizationSessions.isEmpty)
            #expect(recorder.isRecording && recorder.elapsedSeconds == 17)
            #expect(recorder.lastError == "current capture warning")
            #expect(vm.liveRecordingWarning == "current capture banner")
            #expect(vm.selectedRecording?.id == chosen.id, "后台完成不能切走用户正在查看的条目")
            recorder.onRecordingWarning?("still active")
            recorder.onRecordingStatus?(nil)
            recorder.onRequestStopForDiskPressure?()
            #expect(warnings == 1 && statuses == 1 && diskStops == 1)
            let rows = try context.fetch(FetchDescriptor<AudioRecording>())
            #expect(rows.count == (firstFails ? 2 : 3))
            let secondRow = try #require(rows.first { $0.folderName == second.folderURL.lastPathComponent })
            #expect(secondRow.recordingSource == RecordingSource.systemAudio.rawValue)
            #expect(secondRow.createdAt == second.captured.startedAt)
            #expect(try await AudioConverter.getDuration(of: secondRow.fileURL) > 0)
            if outcome == .reportFails {
                #expect(vm.recordingFeedback == nil, "关键报告写入失败不能发布保存成功")
                #expect(throws: (any Error).self) { try RecordingCaptureReportStore.load(in: first.folderURL) }
            } else {
                let report = try #require(try RecordingCaptureReportStore.load(in: first.folderURL))
                #expect(report.issues.contains(.captureWarning))
                if firstFails {
                    #expect(report.skippedSegments == first.captured.micURLs.map(\.lastPathComponent))
                }
            }
            if firstFails {
                #expect(vm.showError && vm.recordingFailureFolder == first.folderURL)
                #expect(FileManager.default.fileExists(atPath: first.captured.micURLs[0].path))
            } else {
                let firstRow = try #require(rows.first { $0.folderName == first.folderURL.lastPathComponent })
                #expect(firstRow.recordingSource == RecordingSource.microphone.rawValue)
                #expect(firstRow.createdAt == first.captured.startedAt)
                #expect(!vm.showError)
            }
            recorder.isRecording = false
        }
    }

    @Test("取消当前展示的回声消除只影响该会话，另一条照常处理并保留自己的进度")
    func echoCancellationIsScopedToDisplayedSession() async throws {
        try await withStorage {
            let recorder = MeetingRecorderService(prepareForRecording: {})
            let first = recorder.beginFinalization(try captured(source: .mixed,
                report: RecordingCaptureReport(issues: [.captureWarning]), seconds: 4, echoReductionEnabled: true))
            let second = recorder.beginFinalization(try captured(source: .mixed,
                report: RecordingCaptureReport(issues: [.captureWarning]), seconds: 4, echoReductionEnabled: true))
            defer { recorder.finishFinalization(first); recorder.finishFinalization(second) }
            for session in [first, second] {
                let urls = session.captured.micURLs + session.captured.sysURLs
                let starts = Dictionary(uniqueKeysWithValues: urls.map { ($0.lastPathComponent, 0.0) })
                try JSONEncoder().encode(RecordingSegmentTimeline(starts: starts, end: 4)).write(
                    to: session.folderURL.appendingPathComponent(RecordingSegmentTimeline.fileName), options: .atomic)
            }
            let firstTask = Task { await first.merge() }
            try await waitUntil { first.canCancelEchoReduction }
            let secondTask = Task { await second.merge() }
            #expect(recorder.canCancelEchoReduction)
            recorder.requestCancelEchoReduction()
            #expect(await firstTask.value == first.captured.finalURL)
            #expect(await secondTask.value == second.captured.finalURL)
            let firstFiles = try FileManager.default.contentsOfDirectory(at: first.folderURL, includingPropertiesForKeys: nil)
            let secondFiles = try FileManager.default.contentsOfDirectory(at: second.folderURL, includingPropertiesForKeys: nil)
            #expect(!firstFiles.contains { $0.lastPathComponent.contains("_mic_clean_") })
            #expect(secondFiles.contains { $0.lastPathComponent.contains("_mic_clean_") }, "另一会话不能继承取消标记")
            #expect(first.mergePhase == .saving && second.mergePhase == .saving)
            #expect(second.mergeProgressCompleted == second.mergeProgressTotal)
            #expect(first.lastError == nil && second.lastError == nil)
            recorder.finishFinalization(first)
            #expect(recorder.isMerging && recorder.mergePhase == .saving)
            #expect(FileSyncService.mergeMarkerHoldsRecovery(at: second.folderURL))
        }
    }

    /// 显式开启且已有麦克风权限时，仅录制零缓冲到临时目录。
    @Test("真实引擎：上一条混音及保存期间开始下一条，旧回调不能停掉新录音",
          .enabled(if: ProcessInfo.processInfo.environment["MEMOZIA_VERIFY_RECORDING_OVERLAP"] == "1",
                   "需要显式启用 MEMOZIA_VERIFY_RECORDING_OVERLAP"),
          .enabled(if: AVAudioApplication.shared.recordPermission == .granted,
                   "测试宿主需要已有麦克风权限"))
    func realCaptureCanRestartBeforePreviousSaveFinishes() async throws {
        try await withStorage {
            let recorder = MeetingRecorderService(prepareForRecording: {})
            var pending: [UUID: CheckedContinuation<Void, Never>] = [:]
            var gatedIDs: [UUID] = []
            let vm = RecordingViewModel(meetingRecorder: recorder, finalizeAudio: { session in
                if gatedIDs.count < 2 {
                    gatedIDs.append(session.id)
                    await withCheckedContinuation { pending[session.id] = $0 }
                }
                return await session.merge()
            })
            let context = try context()
            let config = RecordingConfig(source: .microphone, autoMuteDetection: false, startMuted: true)
            var firstStop: Task<Void, Never>?
            var secondStop: Task<Void, Never>?
            do {
                vm.startMeetingRecording(config: config, context: context)
                try await waitUntil { vm.isMeetingRecording && vm.activeRecordingSource != nil }
                let firstCaptureID = try #require(recorder.recordingSessionID)
                let staleWarning = recorder.onRecordingWarning
                let staleStatus = recorder.onRecordingStatus
                let staleDiskStop = recorder.onRequestStopForDiskPressure
                try await Task.sleep(for: .milliseconds(300))
                firstStop = Task { await vm.stopMeetingRecording(context: context, source: .microphone) }
                try await waitUntil { pending.count == 1 }
                #expect(!vm.isMeetingRecording && vm.isMergingAudio)
                let oldFolder = try #require(recorder.finalizationSessions.first).folderURL

                vm.startMeetingRecording(config: config, context: context)
                try await waitUntil { vm.isMeetingRecording && vm.activeRecordingSource != nil }
                #expect(recorder.recordingSessionID != firstCaptureID)
                #expect(recorder.activeRecordingFolderNames.count == 2)
                staleWarning?("stale warning")
                staleStatus?("stale recovery")
                staleDiskStop?()
                try await Task.sleep(for: .milliseconds(100))
                #expect(vm.isMeetingRecording && vm.liveRecordingWarning == nil)

                secondStop = Task { await vm.stopMeetingRecording(context: context, source: .microphone) }
                try await waitUntil { pending.count == 2 }
                #expect(recorder.finalizationSessions.count == 2)
                vm.startMeetingRecording(config: config, context: context)
                try await waitUntil { vm.isMeetingRecording && vm.activeRecordingSource != nil }
                #expect(recorder.activeRecordingFolderNames.count == 3)
                pending.removeValue(forKey: gatedIDs[1])?.resume()
                await secondStop?.value
                #expect(vm.isMeetingRecording && recorder.finalizationSessions.count == 1)
                pending.removeValue(forKey: gatedIDs[0])?.resume()
                await firstStop?.value
                #expect(vm.isMeetingRecording && vm.activeRecordingSource == .microphone)
                #expect(!vm.isMergingAudio && vm.liveRecordingWarning == nil)
                #expect(recorder.onRecordingWarning != nil && recorder.onRecordingStatus != nil)
                #expect(recorder.onRequestStopForDiskPressure != nil)
                #expect(!recorder.activeRecordingFolderNames.contains(oldFolder.lastPathComponent))
                #expect(vm.selectedRecording == nil, "旧录音保存不能抢走新录音期间的界面")
                try await Task.sleep(for: .milliseconds(300))
                await vm.stopMeetingRecording(context: context, source: .microphone)
                let rows = try context.fetch(FetchDescriptor<AudioRecording>())
                #expect(rows.count == 3 && Set(rows.map(\.folderName)).count == 3)
                #expect(!vm.showError && !recorder.isMerging && !recorder.isRecording)
                for row in rows {
                    let file = try AVAudioFile(forReading: row.fileURL)
                    #expect(file.length > 0)
                    #expect(try await AudioConverter.getDuration(of: row.fileURL) > 0)
                    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 128))
                    try file.read(into: buffer)
                    let samples = try #require(buffer.floatChannelData)[0]
                    #expect((0..<Int(buffer.frameLength)).allSatisfy { abs(samples[$0]) < 0.00001 })
                }
            } catch {
                for continuation in pending.values { continuation.resume() }
                pending.removeAll()
                await firstStop?.value
                await secondStop?.value
                await recorder.finalizeForTermination()
                throw error
            }
        }
    }
}
