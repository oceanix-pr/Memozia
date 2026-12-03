import XCTest
import Vision

/// Exercise macOS menu commands and the real sheets in isolated, empty storage.
@MainActor
final class FirstUseUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testLibrarySearchAndNoteDraft() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        // 用临时普通文件模拟无法创建子目录的情况，保存会在加密和写入之前失败。
        let unavailable = home.appendingPathComponent("Entries")
        try Data().write(to: unavailable, options: .atomic)
        let app = XCUIApplication()
        app.launchEnvironment["CFFIXED_USER_HOME"] = home.path
        app.launchArguments = [
            "--ui-testing", "--first-use-ui-test", "-ApplePersistenceIgnoreState", "YES",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-AppInterfaceLanguage", "zh-Hans",
            "-app_experience_mode", "standard", "-Memozia_storage_directory", unavailable.path,
            "-hasAcceptedPrivacyPolicy", "YES", "-privacyPolicyVersion", "7.1",
            "-hasCompletedOnboarding", "NO", "-onboardingCompletedVersion", ""
        ]
        app.launch()
        app.activate()
        defer { app.terminate() }
        let newNote = app.buttons["library.newNote"]
        XCTAssertTrue(newNote.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["firstRecord"].isHittable)
        XCTAssertTrue(app.buttons["library.import"].isHittable)
        XCTAssertTrue(app.buttons["toolbar.import"].isHittable)
        XCTAssertTrue(app.buttons["toolbar.newNote"].isHittable)
        attach(app.windows.firstMatch, "library-start")

        let search = app.textFields["library.fullTextSearch"]
        let window = app.windows.firstMatch
        window.typeKey("f", modifierFlags: .command)
        search.typeKey("7", modifierFlags: [])
        XCTAssertEqual(search.value as? String, "7")
        let clear = app.buttons["library.clearSearch"]
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        XCTAssertGreaterThanOrEqual(clear.frame.width, 28)
        XCTAssertGreaterThanOrEqual(clear.frame.height, 28)
        // 输入法状态浮窗消失前，向控件直接发送按键会被 XCUITest 判定为界面中断。
        XCTAssertTrue(app.dialogs.firstMatch.waitForNonExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(clear.waitForNonExistence(timeout: 3))

        newNote.click()
        let sheet = app.sheets.firstMatch
        let save = sheet.buttons["newNote.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        let draft = "8"
        sheet.typeKey(XCUIKeyboardKey(rawValue: draft), modifierFlags: [])
        XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        XCTAssertTrue(app.dialogs.firstMatch.waitForNonExistence(timeout: 5))
        attachSheet(app, "library-draft")
        app.typeKey(.return, modifierFlags: .command)
        let error = sheet.descendants(matching: .any)["newNote.saveError"].firstMatch
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(sheet.textViews.firstMatch.value as? String, draft)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
    }

    func testGermanFirstUse() throws {
        try checkFirstUse(language: "de", help: "Hilfe", guide: "Erste Schritte",
                          faq: "Besprechungsprotokoll", helpTitle: "Memozia-Hilfe")
    }

    func testLibraryRowsAfterInsertingNotes() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let app = XCUIApplication()
        app.launchEnvironment["CFFIXED_USER_HOME"] = home.path
        app.launchEnvironment["MEMOZIA_EPHEMERAL_TEST_ENCRYPTION"] = "1"
        app.launchArguments = [
            "--ui-testing", "--first-use-ui-test", "-ApplePersistenceIgnoreState", "YES",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-AppInterfaceLanguage", "en",
            "-app_experience_mode", "standard",
            "-Memozia_storage_directory", home.appendingPathComponent("Entries").path,
            "-hasAcceptedPrivacyPolicy", "YES", "-privacyPolicyVersion", "7.1",
            "-hasCompletedOnboarding", "YES"
        ]
        app.launch()
        app.activate()
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["toolbar.newNote"].waitForExistence(timeout: 15))

        for (index, marker) in ["101", "202", "303", "404"].enumerated() {
            app.buttons["toolbar.newNote"].click()
            let sheet = app.sheets.firstMatch
            let save = sheet.buttons["newNote.save"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            sheet.textViews["newNote.editor"].typeText(marker)
            XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: true, timeout: 5))
            XCTAssertTrue(app.dialogs.firstMatch.waitForNonExistence(timeout: 5))
            app.typeKey(.return, modifierFlags: .command)
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
            attach(app.windows.firstMatch, "library-insert-\(marker)")
            let outline = app.outlines.firstMatch
            XCTAssertTrue(outline.waitForExistence(timeout: 5))
            XCTAssertTrue(outline.outlineRows.element(boundBy: index + 1).waitForExistence(timeout: 5))
            XCTAssertEqual(outline.outlineRows.count, index + 2)
        }
        // 叠影仍有正确的 AX 行数，必须检查截图里实际绘制的标题。
        try assertRenderedTitle("404", in: app.outlines.firstMatch.outlineRows.element(boundBy: 1))
        XCTAssertFalse(app.popUpButtons["entrySummaryLanguage"].exists)
        app.buttons["One-Click Processing"].click()
        let preview = app.sheets.firstMatch
        XCTAssertTrue(preview.buttons["Start Processing"].waitForExistence(timeout: 5))
        XCTAssertFalse(preview.popUpButtons["entrySummaryLanguage"].exists)
        XCTAssertFalse(preview.popUpButtons["entrySpokenLanguage"].exists)
        attachSheet(app, "one-click-without-language-pickers")
        preview.buttons["Cancel"].click()
        XCTAssertTrue(preview.waitForNonExistence(timeout: 5))

        let search = app.textFields["library.fullTextSearch"]
        app.windows.firstMatch.typeKey("f", modifierFlags: .command)
        search.typeText("202")
        let rows = app.outlines.firstMatch.outlineRows
        let filtered = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == 2"), object: rows)
        XCTAssertEqual(XCTWaiter.wait(for: [filtered], timeout: 5), .completed)
        try assertRenderedTitle("202", in: rows.element(boundBy: 1))
        app.buttons["library.clearSearch"].click()
        XCTAssertTrue(rows.element(boundBy: 4).waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 5)
        try assertRenderedTitle("404", in: rows.element(boundBy: 1))

        let disclosure = rows.element(boundBy: 0).disclosureTriangles.firstMatch
        XCTAssertTrue(disclosure.exists)
        disclosure.click()
        XCTAssertTrue(rows.element(boundBy: 1).waitForNonExistence(timeout: 5))
        disclosure.click()
        XCTAssertTrue(rows.element(boundBy: 4).waitForExistence(timeout: 5))
        try assertRenderedTitle("404", in: rows.element(boundBy: 1))
        attach(app.windows.firstMatch, "library-insert-search-collapse")
    }

    private func assertRenderedTitle(_ title: String, in row: XCUIElement,
                                     file: StaticString = #filePath, line: UInt = #line) throws {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = false
        // 只读该行上半部的标题，排除下方正文预览及时间戳。
        request.regionOfInterest = CGRect(x: 0.16, y: 0.5, width: 0.53, height: 0.5)
        try VNImageRequestHandler(data: row.screenshot().pngRepresentation).perform([request])
        let rendered = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        let words = rendered.flatMap { $0.split(whereSeparator: \.isWhitespace).map(String.init) }
        XCTAssertTrue(words.contains(title), "Rendered title must remain legible: \(rendered)", file: file, line: line)
    }

    func testLanguageSettingsInBothModes() throws {
        for mode in ["standard", "pro"] {
            let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: home) }
            let app = XCUIApplication()
            app.launchEnvironment["CFFIXED_USER_HOME"] = home.path
            app.launchArguments = [
                "--ui-testing", "--first-use-ui-test", "-ApplePersistenceIgnoreState", "YES",
                "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-AppInterfaceLanguage", "en",
                "-app_experience_mode", mode, "-Memozia_storage_directory", home.appendingPathComponent("Entries").path,
                "-whisper_language", "zh", "-whisper_chinese_script", "traditional", "-summary_output_language", "de",
                "-hasAcceptedPrivacyPolicy", "YES", "-privacyPolicyVersion", "7.1", "-hasCompletedOnboarding", "YES"
            ]
            app.launch()
            app.activate()
            defer { app.terminate() }
            XCTAssertTrue(app.buttons["toolbar.newNote"].waitForExistence(timeout: 15))
            app.menuBars.firstMatch.menuBarItems["Memozia"].click()
            app.menuItems["Settings…"].click()
            attachSheet(app, "\(mode)-language-settings-opened")
            let spoken = app.popUpButtons["settings.spokenLanguage"]
            XCTAssertTrue(spoken.waitForExistence(timeout: 5))
            let script = app.popUpButtons["settings.transcriptScript"]
            let summary = app.popUpButtons["settings.summaryLanguage"]
            XCTAssertTrue(script.exists)
            XCTAssertTrue(summary.exists)
            XCTAssertEqual(summary.value as? String, "Deutsch")
            for _ in 0..<5 where !spoken.isHittable {
                let scrolls = app.sheets.firstMatch.scrollViews
                XCTAssertGreaterThan(scrolls.count, 0)
                scrolls.element(boundBy: scrolls.count - 1).scroll(byDeltaX: 0, deltaY: -300)
            }
            spoken.click()
            app.menuItems["English"].click()
            XCTAssertTrue(script.waitForNonExistence(timeout: 5))
            summary.click()
            app.menuItems["日本語"].click()
            XCTAssertEqual(summary.value as? String, "日本語")
            attachSheet(app, "\(mode)-language-settings")
            app.terminate()
        }
    }

    func testArabicFirstUse() throws {
        try checkFirstUse(language: "ar", help: "مساعدة", guide: "دليل البدء",
                          faq: "محضر", helpTitle: "مساعدة Memozia")
    }

    private func checkFirstUse(language: String, help: String, guide: String, faq: String, helpTitle: String) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = XCUIApplication()
        app.launchEnvironment["CFFIXED_USER_HOME"] = folder.path
        app.launchArguments = ["--ui-testing", "--first-use-ui-test", "-ApplePersistenceIgnoreState", "YES", "-AppleLanguages", "(\(language))",
                               "-AppleLocale", language, "-AppInterfaceLanguage", language, "-app_experience_mode", "standard",
                               "-Memozia_storage_directory", folder.appendingPathComponent("Entries").path,
                               "-standard_recording_mode", "unset", "-hasAcceptedPrivacyPolicy", "NO"]
        app.launch()
        app.activate()
        defer { app.terminate() }
        let privacy = app.sheets.firstMatch
        let accept = privacy.buttons["acceptPrivacy"]
        XCTAssertTrue(accept.waitForExistence(timeout: 15))
        app.activate()
        let languageMenu = privacy.popUpButtons["interfaceLanguage"]
        XCTAssertTrue(languageMenu.waitForExistence(timeout: 5))
        XCTAssertFalse(accept.isEnabled)
        attachSheet(app, "\(language)-privacy")
        languageMenu.click()
        XCTAssertTrue(app.menuItems["English"].waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])

        // Exercise the first main window after consent without changing the user's stored consent.
        app.terminate()
        app.launchArguments.removeLast(2)
        app.launchArguments += ["-hasAcceptedPrivacyPolicy", "YES", "-privacyPolicyVersion", "7.1",
                                "-hasCompletedOnboarding", "NO", "-onboardingCompletedVersion", ""]
        app.launch()
        app.activate()
        let record = app.buttons["firstRecord"]
        XCTAssertTrue(record.waitForExistence(timeout: 15))
        attach(app.windows.firstMatch, "\(language)-library")
        XCTAssertTrue(app.buttons["toolbar.import"].isHittable)
        XCTAssertTrue(app.buttons["toolbar.newNote"].isHittable)
        let firstGuide = app.descendants(matching: .any)["firstUseGuide"].firstMatch
        XCTAssertTrue(firstGuide.waitForExistence(timeout: 5))
        firstGuide.click()
        let guideWindow = app.windows[guide]
        let closeGuide = guideWindow.buttons["closeGettingStarted"]
        XCTAssertTrue(closeGuide.waitForExistence(timeout: 5))
        closeGuide.click()
        XCTAssertTrue(guideWindow.waitForNonExistence(timeout: 8))
        record.click()
        XCTAssertTrue(app.buttons["startMeeting_inPersonMeeting"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["startMeeting_onlineMeeting"].isHittable)
        let meetingSheet = app.sheets.firstMatch
        meetingSheet.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(meetingSheet.waitForNonExistence(timeout: 8))

        let bar = app.menuBars.firstMatch
        let helpMenu = bar.menuBarItems[help]
        let menu = helpMenu.exists ? helpMenu : bar.menuBarItems.element(boundBy: bar.menuBarItems.count - 1)
        var initialPage: String?
        for pass in 0..<2 {
            menu.click()
            menu.menuItems[guide].click()
            let window = app.windows[guide]
            let close = window.buttons["closeGettingStarted"]
            XCTAssertTrue(close.waitForExistence(timeout: 5))
            app.activate()
            let next = window.buttons["nextGuidePage"]
            XCTAssertTrue(next.wait(for: \.isHittable, toEqual: true, timeout: 8))
            XCTAssertEqual(next.frame.midX < close.frame.midX, language == "ar",
                           "Guide navigation must follow the interface reading direction")
            let heading = window.staticTexts["guidePageTitle"]
            if pass == 0 {
                initialPage = heading.value as? String ?? heading.label
                next.click()
                XCTAssertNotEqual(heading.value as? String ?? heading.label, initialPage)
                attach(window, "\(language)-guide")
                close.click()
            } else {
                XCTAssertEqual(heading.value as? String ?? heading.label, initialPage)
                window.typeKey(.escape, modifierFlags: [])
            }
            XCTAssertTrue(window.waitForNonExistence(timeout: 8))
        }

        menu.click()
        menu.menuItems[helpTitle].click()
        let search = app.textFields["helpSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        app.activate()
        search.click()
        search.typeText(faq)
        let destination = app.buttons["helpOpenIntelligence"]
        XCTAssertTrue(destination.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["closeHelp"].frame.midX < search.frame.midX, language == "ar")
        attachSheet(app, "\(language)-help")
        XCTAssertTrue(destination.wait(for: \.isHittable, toEqual: true, timeout: 8))
        destination.click()
        let about = app.descendants(matching: .any)["settingsSection_about"].firstMatch
        XCTAssertTrue(about.waitForExistence(timeout: 5))
        about.click()
        let interfaceLanguage = app.popUpButtons["interfaceLanguage"]
        XCTAssertTrue(interfaceLanguage.waitForExistence(timeout: 5))
        XCTAssertEqual(about.frame.midX > interfaceLanguage.frame.midX, language == "ar",
                       "Settings sidebar must be at the leading edge")
        attachSheet(app, "\(language)-settings")
    }

    private func attachSheet(_ app: XCUIApplication, _ name: String) {
        let sheet = app.sheets.firstMatch
        attach(sheet.exists ? sheet : app.windows.firstMatch, name)
    }

    private func attach(_ window: XCUIElement, _ name: String) {
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
