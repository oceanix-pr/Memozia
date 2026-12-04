import XCTest
import AppKit

/// Opt-in media capture, temporarily copied into MemoziaUITests (see README.md).
/// Uses the real views, an in-memory database, a temporary home and a process-only key.
@MainActor
final class HomepageCaptureUITests: XCTestCase {
    struct Fixture: Decodable {
        let language: String
        let locale: String
        let title: String
        let otherTitles: [String]
        let speakers: [String]
        let transcript: [String]
        let speakerOrder: [Int]
        let summary: String
        let tasks: [String]
        let summaryTab: String
        let writeButton: String
        let closeButton: String
    }

    func testCaptureHomepage() throws {
        continueAfterFailure = false
        let environment = ProcessInfo.processInfo.environment
        guard let fixtureJSON = environment["MEMOZIA_CAPTURE_FIXTURES_JSON"] else {
            throw XCTSkip("Set MEMOZIA_CAPTURE_FIXTURES_JSON to capture homepage media.")
        }
        let fixtures = try JSONDecoder().decode([Fixture].self, from: Data(fixtureJSON.utf8))
        for fixture in fixtures {
            try capture(fixture)
        }
    }

    private func capture(_ fixture: Fixture) throws {
        XCTAssertEqual(fixture.speakerOrder.count, fixture.transcript.count)
        XCTAssertTrue(fixture.speakerOrder.allSatisfy { fixture.speakers.indices.contains($0) })
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("Memozia-Homepage-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let entries = home.appendingPathComponent("Entries")
        try seed(fixture, at: entries)
        let app = XCUIApplication()
        app.launchEnvironment["CFFIXED_USER_HOME"] = home.path
        app.launchEnvironment["MEMOZIA_EPHEMERAL_TEST_ENCRYPTION"] = "1"
        app.launchArguments = [
            "--ui-testing", "--first-use-ui-test", "-ApplePersistenceIgnoreState", "YES",
            "-AppleLanguages", "(\(fixture.language))", "-AppleLocale", fixture.locale,
            "-AppInterfaceLanguage", fixture.language, "-app_experience_mode", "standard",
            "-Memozia_storage_directory", entries.path,
            "-hasAcceptedPrivacyPolicy", "YES", "-privacyPolicyVersion", "7.1",
            "-hasCompletedOnboarding", "YES", "-onboardingCompletedVersion", "9.9.3",
            "-AppleInterfaceStyle", "Light"
        ]
        app.launch()
        app.activate()
        defer { app.terminate() }
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20))
        let refresh = app.buttons["library.refresh"]
        XCTAssertTrue(refresh.waitForExistence(timeout: 15))
        refresh.click()
        let meeting = app.outlines.firstMatch.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", fixture.title)).firstMatch
        XCTAssertTrue(meeting.waitForExistence(timeout: 20))
        let dismiss = window.buttons.matching(NSPredicate(
            format: "label == %@ AND identifier != %@", fixture.closeButton, "_XCUI:CloseWindow"
        )).firstMatch
        if dismiss.waitForExistence(timeout: 1) {
            dismiss.click()
            XCTAssertTrue(dismiss.waitForNonExistence(timeout: 3))
        }
        window.typeKey(.escape, modifierFlags: [])
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)).click()
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        attach(window, fixture.language, "01-workspace")
        meeting.click()
        XCTAssertTrue(app.buttons["playback.toggle"].waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        attach(window, fixture.language, "02-transcript")
        let summary = app.radioButtons[fixture.summaryTab]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        for _ in 0..<3 {
            app.activate()
            summary.click()
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            if String(describing: summary.value ?? "") == "1" { break }
            summary.typeKey(fixture.language == "ar" ? .leftArrow : .rightArrow, modifierFlags: [])
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            if String(describing: summary.value ?? "") == "1" { break }
        }
        let write = app.buttons[fixture.writeButton]
        XCTAssertTrue(write.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        attach(window, fixture.language, "03-summary")
        // Scroll the actual summary view. Never invoke inference or Reminders.
        let content = try XCTUnwrap(window.scrollViews.allElementsBoundByIndex.last)
        content.scroll(byDeltaX: 0, deltaY: -650)
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        attach(window, fixture.language, "04-action-items")
    }

    private func attach(_ window: XCUIElement, _ language: String, _ name: String) {
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = "homepage_\(language)_\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func seed(_ fixture: Fixture, at root: URL) throws {
        let titles = [fixture.title] + fixture.otherTitles
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMddHHmmss"
        for (index, title) in titles.enumerated() {
            // Keep every entry in the current month, which the sidebar expands by default.
            let date = today.addingTimeInterval(TimeInterval(36_000 - index * 3600))
            let stamp = formatter.string(from: date)
            let month = String(stamp.prefix(4)) + "-" + String(stamp.dropFirst(4).prefix(2))
            let folder = root.appendingPathComponent(month)
                .appendingPathComponent(stamp)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let isNote = index == titles.count - 1
            try json(["title": title, "itemType": isNote ? "quicknote" : "recording", "isHidden": false],
                     to: folder.appendingPathComponent("meta.json"))
            if isNote {
                try fixture.transcript[0].write(to: folder.appendingPathComponent("source.txt"), atomically: true, encoding: .utf8)
                continue
            }
            // A playable silent fixture; no recorded voice or personal content.
            let duration = 400 - index * 60
            let samples = duration * 8000
            var wave = Data()
            func ascii(_ string: String) { wave.append(contentsOf: string.utf8) }
            func le<T: FixedWidthInteger>(_ value: T) {
                var value = value.littleEndian
                withUnsafeBytes(of: &value) { wave.append(contentsOf: $0) }
            }
            ascii("RIFF"); le(UInt32(36 + samples * 2)); ascii("WAVEfmt "); le(UInt32(16))
            le(UInt16(1)); le(UInt16(1)); le(UInt32(8000)); le(UInt32(16000))
            le(UInt16(2)); le(UInt16(16)); ascii("data"); le(UInt32(samples * 2))
            wave.append(Data(count: samples * 2))
            try wave.write(to: folder.appendingPathComponent(stamp + ".wav"), options: .atomic)
            if index == 0 {
                let transcript: [[String: Any]] = fixture.transcript.enumerated().map { offset, text in
                    ["startTime": Double(offset * 70), "endTime": Double(offset * 70 + 55),
                     "speaker": fixture.speakers[fixture.speakerOrder[offset]], "text": text]
                }
                try json(transcript, to: folder.appendingPathComponent("transcript.json"))
                try fixture.summary.write(to: folder.appendingPathComponent("summary.md"), atomically: true, encoding: .utf8)
                let items: [[String: Any]] = fixture.tasks.enumerated().map { offset, title in
                    ["id": "demo-task-\(offset)", "title": title, "priority": offset == 0 ? "high" : "medium",
                     "status": "pending", "owner": fixture.speakers[(offset + 1) % fixture.speakers.count],
                     "isUserConfirmed": false]
                }
                try json(["source": "summary", "model": "fictional-demo", "generatedAt": "2026-12-01T02:30:00Z", "items": items],
                         to: folder.appendingPathComponent("todos.json"))
            }
        }
    }

    private func json(_ value: Any, to url: URL) throws {
        try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys])
            .write(to: url, options: .atomic)
    }
}
