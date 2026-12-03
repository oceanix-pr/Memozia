import CryptoKit
import Foundation
import SwiftData
import Synchronization
import Testing
@testable import Memozia

@MainActor
@Suite(.serialized)
struct ArchitectureBoundaryTests {
    private func context() -> ModelContext {
        ModelContext(StartupModelContainerFactory.makeTransient())
    }

    @Test func backgroundSummaryKeepsItsApprovedDestination() throws {
        let context = context()
        let config = LLMConfig(name: "test", baseURL: "https://approved.example/v1", modelName: "model", isLocal: false)
        context.insert(config)
        try context.save()
        let approval = LLMTaskApproval(config: config)
        let entry = BackgroundTaskEntry(kind: .summary, folderName: "test", llmConfigID: config.id, llmApproval: approval)
        let decoded = try JSONDecoder().decode(BackgroundTaskEntry.self, from: JSONEncoder().encode(entry))
        #expect(try BackgroundWorker.fetchLLMConfig(for: decoded, context: context) === config)
        config.baseURL = "https://changed.example/v1"
        #expect(throws: BackgroundTaskFailureCode.llmConfigChanged) {
            try BackgroundWorker.fetchLLMConfig(for: decoded, context: context)
        }
        #expect(throws: BackgroundTaskFailureCode.llmConfigChanged) { try approval.resolve(in: context) }
        context.delete(config)
        try context.save()
        let other = LLMConfig(name: "other", baseURL: "https://other.example/v1", modelName: "other", isLocal: false)
        context.insert(other)
        #expect(throws: BackgroundTaskFailureCode.missingLLMConfig) {
            try BackgroundWorker.fetchLLMConfig(for: decoded, context: context)
        }
    }

    @Test func legacyRemoteTasksRequireApprovalAndBuiltInTasksCanResume() throws {
        let context = context()
        let remote = LLMConfig(name: "remote", baseURL: "https://old.example/v1", modelName: "test", isLocal: false)
        context.insert(remote)
        let legacy = BackgroundTaskEntry(kind: .summary, folderName: "test", llmConfigID: remote.id)
        let decoded = try JSONDecoder().decode(BackgroundTaskEntry.self, from: JSONEncoder().encode(legacy))
        #expect(decoded.llmApproval == nil)
        #expect(throws: BackgroundTaskFailureCode.llmConfigChanged) {
            try BackgroundWorker.fetchLLMConfig(for: decoded, context: context)
        }
        let local = BackgroundTaskEntry(kind: .summary, folderName: "test", llmConfigID: BuiltInQwenModel.id)
        #expect(try BackgroundWorker.fetchLLMConfig(for: local, context: context).isBuiltIn)
    }

    @Test func approvalContainsNoEndpointParametersOrCredentials() throws {
        let config = LLMConfig(name: "test", baseURL: "https://example.test/v1?token=sensitive", modelName: "model", isLocal: false)
        let encoded = String(decoding: try JSONEncoder().encode(LLMTaskApproval(config: config)), as: UTF8.self)
        #expect(!encoded.contains("sensitive") && !encoded.contains("example.test"))
    }

    @Test func unrelatedSettingsNeverDeleteAnUnreadableKey() throws {
        let name = "MemoziaArchitectureSettings-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var stored = "existing key"
        var reads: STTConfigSnapshot.APIKeyReadResult = .readFailed("temporarily unavailable")
        var writes = 0
        var removals = 0
        let store = WhisperAPIKeyStore(read: { reads }, write: { stored = $0; writes += 1 }, remove: { stored = ""; removals += 1 })
        let settings = SettingsViewModel(defaults: defaults, apiKeyStore: store)
        #expect(settings.whisperAPIKeyReadResult.isReadFailed)
        settings.enableSpeakerDiarization.toggle()
        settings.saveSettings()
        #expect(stored == "existing key" && writes == 0 && removals == 0)
        reads = .value(stored)
        settings.loadSettings()
        settings.saveSettings()
        #expect(writes == 0 && removals == 0)
        settings.whisperAPIKey = "new key"
        settings.saveSettings()
        #expect(stored == "new key" && writes == 1)
        settings.whisperAPIKey = ""
        settings.saveSettings()
        #expect(stored == "new key" && removals == 0)
        settings.clearWhisperAPIKey()
        #expect(stored.isEmpty && removals == 1 && settings.whisperAPIKeyReadResult == .absent)
    }

    @Test func readOnlyMigrationPreservesTheRealStoresCursor() async throws {
        let name = "MemoziaArchitectureMigration-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(20, forKey: "encryption_migration_cursor")
        let context = context()
        try await EncryptionService.migrateEncryption(context: context, capability: .readOnlyTransient, defaults: defaults)
        #expect(defaults.integer(forKey: "encryption_migration_cursor") == 20)
        #expect(!defaults.bool(forKey: "encryption_migration_completed"))
    }

    @Test func archivedEncryptionCanBeReadWithoutCreatingAPrimaryKey() throws {
        let legacy = SymmetricKey(size: .bits256)
        let sealed = try AES.GCM.seal(Data("old text".utf8), using: legacy)
        let plain = try EncryptionService.openSealedData(try #require(sealed.combined), using: nil, legacyKey: { legacy })
        #expect(String(decoding: plain, as: UTF8.self) == "old text")
    }

    nonisolated private static let source = "请联系 13800138000 或 demo@example.com"

    nonisolated private static func stream(_ fragments: [String]) -> String {
        fragments.map { part in
            let json = try! JSONSerialization.data(withJSONObject: ["choices": [["delta": ["content": part]]]])
            return "data: " + String(decoding: json, as: UTF8.self) + "\n\n"
        }.joined() + "data: [DONE]\n\n"
    }

    private func remote(_ host: String) throws -> LLMConfigSnapshot {
        try LLMConfigSnapshot(config: LLMConfig(name: "OCR test", baseURL: "https://\(host)/v1", modelName: "test", isLocal: false))
    }

    nonisolated private static func checkScrubbed(_ request: URLRequest) {
        let body = TodoHTTPFixture.body(request)
        let messages = body["messages"] as? [[String: String]] ?? []
        let text = messages.map { $0["content"] ?? "" }.joined()
        #expect(!text.contains("13800138000") && !text.contains("demo@example.com"))
        #expect(text.contains("[电话1]") && text.contains("[邮箱1]"))
    }

    @Test func imageOCRSummaryScrubsTheRequestAndRestoresStreamingText() async throws {
        let output = Mutex("")
        let reasoning = Mutex("")
        let fixture = TodoHTTPFixture(host: "ocr-\(UUID().uuidString).example") { request in
            Self.checkScrubbed(request)
            return .sse(Self.stream(["联系 [电", "话1] 或 [邮箱1]"]))
        }
        defer { fixture.close() }
        let result = try await LLMService.generateSummaryFromImage(
            imageData: Data(), config: remote(fixture.host),
            onToken: { token in output.withLock { $0 += token } },
            onReasoning: { token in reasoning.withLock { $0 += token } },
            session: fixture.session, recognizeText: { _ in Self.source }
        )
        #expect(result == "联系 13800138000 或 demo@example.com")
        #expect(output.withLock { $0 } == result)
    }

    @Test func imageOCRTodosScrubAndRestoreStructuredFields() async throws {
        let fixture = TodoHTTPFixture(host: "ocr-\(UUID().uuidString).example") { request in
            Self.checkScrubbed(request)
            let content = #"{"items":[{"title":"联系 [电话1]","notes":"[邮箱1]","priority":"none","evidenceQuote":"[电话1]"}]}"#
            let json = try! JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": content]]]])
            return .json(String(decoding: json, as: UTF8.self))
        }
        defer { fixture.close() }
        let result = try await TodoExtractionService.extractFromImage(
            imageData: Data(), config: remote(fixture.host), source: "quicknote", session: fixture.session,
            recognizeText: { _ in Self.source }
        )
        #expect(result.items.first?.title == "联系 13800138000")
        #expect(result.items.first?.notes == "demo@example.com")
    }

    @Test func videoOCRRestoresBothStreamAndCheckpointContent() async throws {
        let output = Mutex("")
        let checkpoint = Mutex("")
        let fixture = TodoHTTPFixture(host: "ocr-\(UUID().uuidString).example") { request in
            Self.checkScrubbed(request)
            return .sse(Self.stream(["联系 [电", "话1] 或 [邮箱1]"]))
        }
        defer { fixture.close() }
        let result = try await LLMService.generateVisualNotes(
            frames: [VideoKeyframe(time: 0, jpegData: Data())], config: remote(fixture.host),
            onToken: { token in output.withLock { $0 += token } },
            onSegmentComplete: { _, _, text in checkpoint.withLock { $0 = text } },
            session: fixture.session, recognizeText: { _ in Self.source }
        )
        #expect(result.allSegmentsCompleted && result.text.contains("13800138000"))
        #expect(output.withLock { $0 } == result.text)
        #expect(checkpoint.withLock { $0 } == result.text)
    }

    @Test func splitEscapedPlaceholdersRestoreWithoutChangingOrdinaryMarkdown() {
        let mapping = PIIScrubMapping(pairs: [(token: "[电话1]", original: "13800138000")])
        let output = Mutex("")
        let stream = PIIRestoringStream(mapping: mapping) { part in output.withLock { $0 += part } }
        let source = "[链接](https://example.com) \\[电话1\\] ［ 电话 1 ］ tail ["
        for character in source { stream.append(String(character)) }
        stream.finish()
        #expect(output.withLock { $0 } == PIIScrubService.restore(source, mapping: mapping))
    }
}
