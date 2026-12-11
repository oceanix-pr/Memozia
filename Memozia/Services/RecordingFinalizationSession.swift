import Foundation
import AVFoundation
import Observation
import os.log

/// 一次停录的收尾会话。只持有冻结的值快照，不读取或修改当前采集器。
/// MainActor 串行管理状态；音频导出与回声消除沿用异步看门狗。
/// 登记到保存完成期间一直持有 .merging，防止磁盘对账接管中间产物。
@MainActor
@Observable
final class RecordingFinalizationSession {
    let captured: CapturedSegments
    var id: UUID { captured.id }
    var folderURL: URL { captured.finalURL.deletingLastPathComponent() }
    private let logger = Logger(subsystem: "app.memozia", category: "RecordingFinalization")

    private(set) var lastError: String?
    private var mergeHadDegradation = false
    private var skippedSegmentNames: [String] = []
    private var repairedSegmentNames: [String] = []
    private var retainedOriginals = false
    private(set) var mergeProjectedFinishAt: Date?
    private(set) var mergePhase: MeetingRecorderService.MergePhase = .inspectingSegments
    private(set) var mergeProgressCompleted = 0
    private(set) var mergeProgressTotal = 0
    private(set) var mergeStageStartedAt: Date? = Date()
    private var echoReductionCancelFlag: CancellationFlag?
    private var ownsMergeMarker = false
    private var mergeTask: Task<URL?, Never>?
    private var hasMerged = false
    private var mergedURL: URL?

    var canCancelEchoReduction: Bool { mergePhase == .echoReduction }
    func requestCancelEchoReduction() { echoReductionCancelFlag?.cancel() }

    var recordingCaptureReport: RecordingCaptureReport {
        var report = captured.report
        if mergeHadDegradation { report.issues.append(.audioDegraded) }
        report.skippedSegments = skippedSegmentNames.isEmpty ? nil : skippedSegmentNames
        report.repairedSegments = repairedSegmentNames.isEmpty ? nil : repairedSegmentNames
        report.retainedOriginals = retainedOriginals ? true : nil
        return report
    }

    init(captured: CapturedSegments) {
        self.captured = captured
        lastError = captured.warning
        let duration = max(captured.estimatedDuration, TimeInterval(max(captured.micURLs.count, captured.sysURLs.count)) * 300)
        mergeProjectedFinishAt = Date().addingTimeInterval(
            FileSyncService.echoReductionTimeout(estimatedAudioDuration: duration)
                + FileSyncService.mergeExportTimeout(estimatedAudioDuration: duration) + 150
        )
        do {
            let payload = FileSyncService.MergeMarkerPayload(
                pid: ProcessInfo.processInfo.processIdentifier, startedAt: Date()
            )
            try JSONEncoder().encode(payload).write(
                to: folderURL.appendingPathComponent(FileSyncService.mergeMarkerName), options: .atomic
            )
            ownsMergeMarker = true
        } catch {
            retainedOriginals = true
            lastError = UserFacingError.summary(for: error)
            PersistenceReporting.reportSaveFailure(error, scene: "登记录音后台收尾")
        }
    }

    /// 同一会话重复等待复用同一导出；不会再次消费已清理的分片。
    func merge() async -> URL? {
        if let mergeTask { return await mergeTask.value }
        if hasMerged { return mergedURL }
        let task = Task {
            await self.mergeSegments(micURLs: captured.micURLs, sysURLs: captured.sysURLs,
                                     outputURL: captured.finalURL, skipEchoReduction: captured.micFormatChanged)
        }
        mergeTask = task
        let result = await task.value
        mergedURL = result
        hasMerged = true
        mergeTask = nil
        mergePhase = .saving
        mergeStageStartedAt = Date()
        return result
    }

    /// 仅由持有此会话的服务在音视频、报告、元数据与索引保存结束后调用。
    func finish() {
        guard ownsMergeMarker else { return }
        FileSyncService.removeMergeMarker(at: folderURL)
        ownsMergeMarker = false
    }

    // MARK: - 音频拼接与合并（分片）

    /// 把各轨分片拼接/合并为最终文件：
    /// - 两轨均有可播放分片：各自顺序拼接后叠加混音导出
    /// - 仅一轨有可播放分片：该轨分片顺序拼接（旧版 m4a 单分片直接改名）
    /// - 全部不可播放（仅旧版 AAC 分片缺 moov atom）：保留分片并提示用户
    /// 完整且无采集故障时清理分片；降级/跳片时全部保留；
    /// 失败时保留分片供手动处理
    /// - Returns: 最终文件 URL；失败返回 nil
    private func mergeSegments(
        micURLs: [URL], sysURLs: [URL], outputURL: URL, skipEchoReduction: Bool
    ) async -> URL? {
        guard ownsMergeMarker else { return nil }
        mergePhase = .inspectingSegments
        mergeStageStartedAt = Date()
        defer { echoReductionCancelFlag = nil }
        let folderURL = outputURL.deletingLastPathComponent()

        var timeline: RecordingSegmentTimeline?
        do { timeline = try RecordingSegmentTimeline.load(in: folderURL) }
        catch {
            retainedOriginals = true
            lastError = String(localized: "录音时间轴保存失败，原始分片已保留。")
            logger.error("无法读取录音时间轴，停止合并并保留原片: \(error.localizedDescription)")
            return nil
        }

        var usable: [URL: URL] = [:]
        var repairedCopies: [URL] = []
        var repairedNames: [String] = []
        defer { removeSegments(repairedCopies) }
        for url in micURLs + sysURLs {
            if await isPlayable(at: url) {
                usable[url] = url
            } else if let repaired = await FileSyncService.repairedPCMContainerCopy(at: url) {
                usable[url] = repaired
                repairedCopies.append(repaired)
                repairedNames.append(url.lastPathComponent)
                // 修复只恢复容器，不改变样本所在的原始时间，不能顺序拼接压缩缺口。
                let start = timeline?.starts[url.lastPathComponent]
                timeline?.starts[repaired.lastPathComponent] = start
            }
        }
        var micOK = micURLs.compactMap { usable[$0] }
        let sysOK = sysURLs.compactMap { usable[$0] }

        skippedSegmentNames = (micURLs + sysURLs).filter { usable[$0] == nil }.map(\.lastPathComponent)
        let skipped = skippedSegmentNames.count
        retainedOriginals = skipped > 0 || !repairedNames.isEmpty || captured.preserveOriginals || captured.report.hasWarning
        if skipped > 0 {
            mergeHadDegradation = true
            logger.warning("跳过 \(skipped) 个不可播放分片（静音期空段或异常退出遗留的未 finalize 分片）")
        }

        let estimatedDuration = max(captured.estimatedDuration, TimeInterval(max(micOK.count, sysOK.count)) * 300)
        // 导出超时上限（秒）：挂起检测用，远大于正常耗时（2.2h 素材实测恢复导出 ~35s）；
        // 基础 10 分钟 + 每小时素材 7.5 分钟，上限 1 小时
        let exportTimeout = FileSyncService.mergeExportTimeout(estimatedAudioDuration: estimatedDuration)
        // 回声消除的独立时间预算：旧实现没有独立预算，该阶段一旦卡住整个停录就无反馈
        let echoTimeout = FileSyncService.echoReductionTimeout(estimatedAudioDuration: estimatedDuration)

        // 预计完成时刻覆盖回声消除、导出及视频封装/保存余量，供退出流程等待全部会话。
        // 在回声消除**之前**起算：两个阶段的耗时都要计入，否则退出流程会按过期时刻提前放弃等待
        mergeProjectedFinishAt = Date().addingTimeInterval(echoTimeout + exportTimeout + 150)

        // 离线参考回声消除：以系统音轨为参考，清掉麦克风轨里泄漏进来的远端声音
        //（远端声音从本地扬声器外放后被麦克风采回，同一句话在两条轨各有一份，
        // 混音后会造成转写重复与说话人误判）。只对已确认可播放的成对分片处理，
        // 任一环节失败/超时/取消都回退为原始分片，不丢音频、不阻断合并入库。
        var createdCleanURLs: [URL] = []
        if !skipEchoReduction, !micOK.isEmpty, !sysOK.isEmpty, captured.echoReductionEnabled,
           await RecordingSegmentTimeline.canReduceEcho(mic: micOK, system: sysOK, timeline: timeline) {
            if let reduced = await runEchoReduction(
                micOK: micOK, sysOK: sysOK, outputURL: outputURL, timeout: echoTimeout
            ) {
                for (original, cleaned) in zip(micOK, reduced.micURLs) {
                    let start = timeline?.starts[original.lastPathComponent]
                    timeline?.starts[cleaned.lastPathComponent] = start
                }
                micOK = reduced.micURLs
                createdCleanURLs = reduced.createdURLs
            }
        }

        mergePhase = .mixing
        mergeStageStartedAt = Date()

        guard !micOK.isEmpty || !sysOK.isEmpty else {
            logger.error("全部分片均不可播放: mic=\(micURLs.count) sys=\(sysURLs.count)")
            lastError = String(localized: "录音分片均已损坏，无法生成最终文件。分片文件已保留在录音文件夹，可用 ffmpeg 等专业工具尝试修复。")
            return nil
        }

        // 合并成功后需清理的全部分片：原始分片 + 回声消除新建的清理分片
        let cleanupURLs = micURLs + sysURLs + createdCleanURLs

        // 两轨均可用：拼接后叠加混音
        if !micOK.isEmpty && !sysOK.isEmpty {
            if await exportMixedComposition(micSegments: micOK, sysSegments: sysOK, outputURL: outputURL, timeout: exportTimeout, timeline: timeline) {
                repairedSegmentNames = repairedNames
                // 只有完整且无采集故障的合并才删除原片；未知/未消费素材保留。
                let shellCount = micURLs.count + sysURLs.count - micOK.count - sysOK.count
                if !retainedOriginals { removeSegments(cleanupURLs) }
                if shellCount > 0 {
                    logger.warning("已保留 \(shellCount) 个未合入分片供修复")
                }
                mergePhase = .saving
                logger.info("音频合并完成: \(outputURL.lastPathComponent)")
                return outputURL
            }
            // 混音导出失败：回退为仅拼接麦克风轨
            mergeHadDegradation = true
            retainedOriginals = true
            logger.error("双轨混音失败，回退为仅麦克风音轨")
            lastError = String(localized: "两条音轨合并失败，已保留麦克风音轨，系统音频可能丢失。")
        } else if micOK.isEmpty, captured.source != .systemAudio {
            mergeHadDegradation = true
            lastError = String(localized: "麦克风声轨无可播放分片，已使用系统音频音轨。")
        } else if sysOK.isEmpty, captured.source == .mixed {
            mergeHadDegradation = true
        }

        retainedOriginals = retainedOriginals || mergeHadDegradation

        // 单轨路径：按时间轴保留缺口（麦克风优先）
        let single = !micOK.isEmpty ? micOK : sysOK
        if let result = await concatOrMove(segments: single, to: outputURL, timeout: exportTimeout, timeline: timeline) {
            // 双轨导出失败后的单轨回退，只能确认被实际选中声轨的分片已修复合入。
            let consumedOriginals = !micOK.isEmpty ? micURLs : sysURLs
            repairedSegmentNames = consumedOriginals.filter {
                guard let prepared = usable[$0] else { return false }
                return prepared != $0
            }.map(\.lastPathComponent)
            // 单轨回退与跳片时保留全部原片，不能删除未合入的另一轨。
            if !retainedOriginals { removeSegments(cleanupURLs) }
            mergePhase = .saving
            logger.info("分片拼接完成: \(outputURL.lastPathComponent)（\(single.count) 片）")
            return result
        }

        // 拼接也失败：保留分片供手动处理
        lastError = (lastError ?? "") + String(format: String(localized: "\n⚠️ 录音分片拼接失败，分片文件已保留在录音文件夹（共 %d 个），请手动处理。"), single.count)
        return nil
    }

    /// 运行回声消除阶段：独立看门狗 + 取消 + 进度。
    ///
    /// 看门狗超时或用户取消时，回退为原始音轨继续合并（不丢音频、不阻断入库）。
    /// 超时属于「操作挂起被放弃」：被等操作成为孤儿任务，可能仍在写清理分片，
    /// 故超时后清理文件夹里残留的 `_mic_clean` 文件，避免留下磁盘垃圾。
    /// - Returns: 处理结果；超时/无可处理结果时返回 nil。
    private func runEchoReduction(
        micOK: [URL],
        sysOK: [URL],
        outputURL: URL,
        timeout: TimeInterval
    ) async -> EchoReductionService.Result? {
        mergePhase = .echoReduction
        mergeProgressCompleted = 0
        mergeProgressTotal = min(micOK.count, sysOK.count)
        mergeStageStartedAt = Date()

        let cancelFlag = CancellationFlag()
        echoReductionCancelFlag = cancelFlag
        let deadline = Date().addingTimeInterval(timeout)
        let resultBox = LockedBox<EchoReductionService.Result?>(nil)

        let finished = await RacingWatchdog.race(
            name: "停录回声消除",
            timeout: timeout,
            onTimeout: { cancelFlag.cancel() }
        ) { [self] in
            let reduced = await EchoReductionService.reduceEcho(
                micURLs: micOK,
                sysURLs: sysOK,
                deadline: deadline,
                isCancelled: { cancelFlag.isCancelled },
                onProgress: { completed, total in
                    Task { @MainActor in
                        guard self.echoReductionCancelFlag === cancelFlag,
                              self.mergePhase == .echoReduction else { return }
                        self.mergeProgressCompleted = completed
                        self.mergeProgressTotal = total
                    }
                }
            )
            resultBox.value = reduced
        }

        echoReductionCancelFlag = nil

        guard finished else {
            // 超时：放弃等待挂起的孤儿任务，回退原始音轨，并清理其可能残留的清理分片
            logger.error("停录回声消除超时（>\(Int(timeout))s），跳过并回退原始音轨")
            removeLeftoverCleanedSegments(in: outputURL.deletingLastPathComponent())
            return nil
        }
        return resultBox.value
    }

    /// 清理因超时/异常中断残留的 `_mic_clean` 分片（这些文件不在任何待合并列表中）。
    /// 仅在回声消除阶段未能正常返回时调用；best-effort，不影响主流程。
    private func removeLeftoverCleanedSegments(in folderURL: URL) {
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: folderURL, includingPropertiesForKeys: nil
        ) else { return }
        for url in items where url.lastPathComponent.contains("_mic_clean") {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// 顺序拼接分片导出为最终 m4a；旧版 m4a 单分片直接移动（零开销），
    /// PCM 分片（caf/wav）必须经导出转为 AAC 容器
    /// - Returns: 输出文件 URL；失败返回 nil
    private func concatOrMove(segments: [URL], to outputURL: URL, timeout: TimeInterval, timeline: RecordingSegmentTimeline?) async -> URL? {
        guard !segments.isEmpty else { return nil }
        var temporaryFiles: [URL] = []
        defer { removeSegments(temporaryFiles) }
        do {
            let composition = AVMutableComposition()
            let track = composition.addMutableTrack(
                withMediaType: .audio,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
            let seconds = try await RecordingSegmentTimeline.append(segments, to: track, timeline: timeline, temporaryFiles: &temporaryFiles)
            guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
                return nil
            }
            if FileManager.default.fileExists(atPath: outputURL.path) {
                try? FileManager.default.removeItem(at: outputURL)
            }
            try await exportWithWatchdog(exporter, outputURL: outputURL, estimatedAudioDuration: seconds, timeout: timeout)
            // 校验可播放性：导出过程被中断会留下容器未 finalize 的损坏文件
            return await isPlayable(at: outputURL) ? outputURL : nil
        } catch {
            logger.error("分片拼接异常: \(error.localizedDescription)")
            return nil
        }
    }

    /// 两条轨各自顺序拼接后叠加混音导出为最终文件
    /// - Returns: 是否成功（含导出后可播放性校验）
    private func exportMixedComposition(micSegments: [URL], sysSegments: [URL], outputURL: URL, timeout: TimeInterval, timeline: RecordingSegmentTimeline?) async -> Bool {
        var temporaryFiles: [URL] = []
        defer { removeSegments(temporaryFiles) }
        do {
            let composition = AVMutableComposition()

            // 麦克风轨：分片顺序拼接
            let micTrack = composition.addMutableTrack(
                withMediaType: .audio,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
            let micSeconds = try await RecordingSegmentTimeline.append(micSegments, to: micTrack, timeline: timeline, temporaryFiles: &temporaryFiles)

            // 系统音频轨：分片顺序拼接，与麦克风同时开始（叠加混音）
            let sysTrack = composition.addMutableTrack(
                withMediaType: .audio,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
            let sysSeconds = try await RecordingSegmentTimeline.append(sysSegments, to: sysTrack, timeline: timeline, temporaryFiles: &temporaryFiles)

            guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
                return false
            }
            if FileManager.default.fileExists(atPath: outputURL.path) {
                try? FileManager.default.removeItem(at: outputURL)
            }
            let estimatedSeconds = max(micSeconds, sysSeconds)
            try await exportWithWatchdog(exporter, outputURL: outputURL, estimatedAudioDuration: estimatedSeconds, timeout: timeout)
            // 导出后校验：导出过程中进程退出/崩溃会留下体积完整但容器未 finalize 的损坏文件
            return await isPlayable(at: outputURL)
        } catch {
            logger.error("混音导出异常: \(error.localizedDescription)")
            return false
        }
    }

    /// 删除已处理的分片文件
    private func removeSegments(_ urls: [URL]) {
        for url in urls {
            do { try FileManager.default.removeItem(at: url) }
            catch { logger.error("清理音频分片失败: \(error.localizedDescription, privacy: .private)") }
        }
    }

    /// 导出挂起看门狗：AVAssetExportSession 偶发永久挂起（20260910 会议事故实证：
    /// 合并卡死、.merging 标记无法释放、半成品残留且无任何用户可见反馈）。
    /// 超时后抛错，由调用方走失败清理路径（defer 释放标记、保留分片供恢复）
    private func exportWithWatchdog(
        _ exporter: AVAssetExportSession,
        outputURL: URL,
        estimatedAudioDuration: TimeInterval,
        timeout: TimeInterval
    ) async throws {
        // AVAssetExportSession 非 Sendable：session 仅由导出任务独占操作，
        // 错误留在 LockedBox 内交接
        nonisolated(unsafe) let session = exporter
        let errorBox = LockedBox<SentError?>(nil)
        // 超时后尽力中止导出；即使不响应取消，RacingWatchdog 也能真正返回
        // （旧版结构化并发组必须 join 挂起的导出子任务，“假超时”会永久卡在停录/退出路径）
        let finished = await RacingWatchdog.race(
            name: "录音合并导出 \(outputURL.lastPathComponent)",
            timeout: timeout,
            onTimeout: {
                // 超时后必须尽力中止导出：否则该导出可能继续往 outputURL 写，
                // 而调用方（合并/抽轨/对账）此后可能已删除或重建同一路径。
                // cancelExport() 在 macOS 27 被标记弃用但仍可用，故无条件调用
                // （仅产生一条弃用警告；旧系统本就依赖它中止挂起的导出）
                session.cancelExport()
            }
        ) {
            do {
                try await session.export(to: outputURL, as: .m4a)
            } catch {
                errorBox.value = SentError(error)
            }
        }
        guard finished else {
            if Task.isCancelled { throw CancellationError() }
            throw MeetingRecorderError.exportTimeout
        }
        if let exportError = errorBox.value {
            throw exportError.value
        }
    }

    /// 校验音频文件可播放（时长 > 0 且有音轨）
    private func isPlayable(at url: URL) async -> Bool {
        let asset = AVURLAsset(url: url)
        guard let duration = try? await asset.load(.duration) else { return false }
        let seconds = CMTimeGetSeconds(duration)
        guard seconds.isFinite, seconds > 0 else { return false }
        let tracks = (try? await asset.loadTracks(withMediaType: .audio)) ?? []
        return !tracks.isEmpty
    }

}
