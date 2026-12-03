import Darwin
import Foundation
import SwiftData
import Testing
@testable import Memozia

/// 使用进程级根目录覆盖，按构建文档中的隔离命令单独执行。
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MEMOZIA_VERIFY_ARCHITECTURE"] == "1"))
struct ArchitectureStorageTests {
    private func withStorage(_ operation: (URL, ModelContext) async throws -> Void) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("MemoziaArchitecture-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        AudioRecording.setRuntimeStorageOverride(root)
        let previousCapability = BackgroundTaskQueue.capability
        BackgroundTaskQueue.installCapability(.readWrite)
        defer {
            AudioRecording.setRuntimeStorageOverride(nil)
            BackgroundTaskQueue.installCapability(previousCapability)
            try? FileManager.default.removeItem(at: root)
        }
        let context = ModelContext(StartupModelContainerFactory.makeTransient())
        try await operation(root, context)
    }

    private func snapshot(_ root: URL) throws -> [String: Data] {
        var result: [String: Data] = [:]
        for path in try FileManager.default.subpathsOfDirectory(atPath: root.path) {
            let url = root.appendingPathComponent(path)
            if try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
                result[path] = try Data(contentsOf: url)
            }
        }
        return result
    }

    @Test func transientScanBrowsesLegacyFilesAndLeavesRepairsToTheLockOwner() async throws {
        try await withStorage { root, context in
            let legacy = root.appendingPathComponent("202612010900")
            let recordingFolder = root.appendingPathComponent("2026-12/20261201090100")
            let existingFolder = root.appendingPathComponent("2026-12/20261201090200")
            for folder in [legacy, recordingFolder, existingFolder] {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            try Data("旧版文字笔记".utf8).write(to: legacy.appendingPathComponent("source.txt"))
            try Data("旧标题".utf8).write(to: legacy.appendingPathComponent("title.txt"))
            let marker = legacy.appendingPathComponent(".merging")
            try Data().write(to: marker)
            try FileManager.default.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: marker.path)
            // 曾经会删除此损坏最终文件并尝试重建分片。
            for name in ["test.m4a", "test_mic_tmp_0001.wav"] {
                let file = recordingFolder.appendingPathComponent(name)
                try Data("incomplete audio".utf8).write(to: file)
                try FileManager.default.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: file.path)
            }
            let transcript = #"[{"startTime":0,"endTime":1,"text":"原始转写"}]"#
            try Data(transcript.utf8).write(to: recordingFolder.appendingPathComponent("transcript.json"))
            try Data("原始总结".utf8).write(to: recordingFolder.appendingPathComponent("summary.md"))
            let existing = AudioRecording(fileName: "existing", fileExtension: "wav", storedFileName: "missing.wav", folderName: existingFolder.lastPathComponent)
            existing.summary = "需要补写的库内总结"
            context.insert(existing)
            try context.save()
            // 另一方持锁时仍可以浏览，扫描不得修改其文件。
            let fd = open(root.appendingPathComponent(".db_ownership.lock").path, O_CREAT | O_RDWR, 0o600)
            #expect(fd >= 0)
            #expect(flock(fd, LOCK_EX | LOCK_NB) == 0)
            defer { close(fd) }
            let before = try snapshot(root)
            let first = await FileSyncService.syncFromDisk(context: context, capability: .readOnlyTransient)
            #expect(first.status == .completed && !first.saveFailed && first.newCount == 2)
            let notes = try context.fetch(FetchDescriptor<QuickNote>())
            #expect(notes.count == 1 && notes.first?.decryptedTextContent == "旧版文字笔记")
            let recordings = try context.fetch(FetchDescriptor<AudioRecording>())
            let imported = try #require(recordings.first { $0.folderName == recordingFolder.lastPathComponent })
            #expect(imported.decryptedSummary == "原始总结")
            #expect(imported.segments.count == 1 && imported.segments.first?.decryptedText == "原始转写")
            let second = await FileSyncService.syncFromDisk(context: context, capability: .readOnlyTransient)
            #expect(second.newCount == 0)
            _ = await EntryMirrorStore.shared.flush()
            #expect(try snapshot(root) == before)
        }
    }

    @Test func offlineRootPreservesPendingWorkerTasks() async throws {
        try await withStorage { root, context in
            let entry = BackgroundTaskEntry(kind: .summary, folderName: "20261201090300", llmConfigID: BuiltInQwenModel.id)
            #expect(BackgroundTaskQueue.enqueue(entry))
            let before = try snapshot(root)
            let offline = root.appendingPathExtension("offline")
            try FileManager.default.moveItem(at: root, to: offline)
            defer { try? FileManager.default.moveItem(at: offline, to: root) }
            let scan = await FileSyncService.syncFromDisk(context: context)
            #expect(scan.status == .failed && !scan.canResumeTasks)
            await BackgroundWorker.drainQueue(context: context)
            #expect(!FileManager.default.fileExists(atPath: root.path))
            #expect(try snapshot(offline) == before)
        }
    }

    @Test func unreadableMonthReportsPartialAndBlocksQueueSettlement() async throws {
        try await withStorage { root, context in
            let month = root.appendingPathComponent("2026-12")
            try FileManager.default.createDirectory(at: month, withIntermediateDirectories: true)
            let entry = BackgroundTaskEntry(kind: .summary, folderName: "20261201090300", llmConfigID: BuiltInQwenModel.id)
            #expect(BackgroundTaskQueue.enqueue(entry))
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: month.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: month.path) }
            let scan = await FileSyncService.syncFromDisk(context: context)
            #expect(scan.status == .partial && scan.unreadableFolderNames == ["2026-12"])
            #expect(!scan.canResumeTasks)
            await BackgroundWorker.drainQueue(context: context)
            let pending = BackgroundTaskQueue.loadFromDisk()
            #expect(pending.tasks.first?.id == entry.id && pending.tasks.first?.attempt == nil)
        }
    }

    @Test func existingFolderWithMissingIndexKeepsItsTask() async throws {
        try await withStorage { root, context in
            let folder = "20261201090300"
            try FileManager.default.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
            // 没有可恢复正文，索引无法重建。文件夹存在时任务仍应保留。
            let entry = BackgroundTaskEntry(kind: .summary, folderName: folder, llmConfigID: BuiltInQwenModel.id)
            #expect(BackgroundTaskQueue.enqueue(entry))
            await BackgroundWorker.drainQueue(context: context)
            let pending = BackgroundTaskQueue.loadFromDisk()
            #expect(pending.tasks.first?.id == entry.id && pending.tasks.first?.attempt == 1)
        }
    }

    @Test func unreadableNoteTextReportsPartialWithoutOverwritingItsFiles() async throws {
        try await withStorage { root, context in
            let folder = root.appendingPathComponent("20261201090300")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let source = folder.appendingPathComponent("source.txt")
            let text = Data("待恢复的原文".utf8)
            try text.write(to: source)
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: source.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: source.path) }
            let result = await FileSyncService.syncFromDisk(context: context)
            #expect(result.status == .partial && result.newCount == 0 && !result.canResumeTasks)
            #expect(result.unreadableFolderNames == [folder.lastPathComponent])
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: source.path)
            #expect(try Data(contentsOf: source) == text)
            #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("meta.json").path))
        }
    }
}
