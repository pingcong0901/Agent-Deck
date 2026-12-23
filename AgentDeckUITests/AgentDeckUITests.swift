import XCTest

/// Walks through the main flows. Screenshots are attached to the test result.
final class AgentDeckUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private static let tabNames = [
        "en": ["Bots", "Tasks", "Projects", "Connections", "Search"],
        "zh-Hans": ["Bot", "任务", "项目", "连接", "搜索"],
        "ms": ["Bot", "Tugasan", "Projek", "Sambungan", "Cari"],
    ]

    @MainActor
    private func launch(language: String = "en", showWelcome: Bool = false, keepData: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(\(language))", "-requireFaceID", "NO", "-notifications", "NO",
            "-hasSeenWelcome", showWelcome ? "NO" : "YES", "-resetData", keepData ? "NO" : "YES",
        ]
        app.launch()
        return app
    }

    @MainActor
    private func capture(_ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func find(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let exists = element.waitForExistence(timeout: 10)
        if !exists { capture("missing-line-\(line)") }
        XCTAssertTrue(exists, "Missing \(element)", file: file, line: line)
        element.tap()
    }

    @MainActor
    private func openTab(_ index: Int, in app: XCUIApplication, language: String = "en") {
        if UIDevice.current.userInterfaceIdiom == .pad {
            // The iPad tab bar is not a tab bar element, so look for its labels.
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", Self.tabNames[language]![index])).firstMatch)
        } else {
            tap(app.tabBars.buttons.element(boundBy: index))
        }
    }

    @MainActor
    private func goBack(in app: XCUIApplication) {
        let back = app.buttons["BackButton"].firstMatch
        tap(back.waitForExistence(timeout: 3) ? back : app.navigationBars.buttons.element(boundBy: 0))
    }

    @MainActor
    private func expectNoTabBar(in app: XCUIApplication, line: UInt = #line) {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return }
        XCTAssertTrue(app.tabBars.firstMatch.waitForNonExistence(timeout: 5), "The tab bar is showing", line: line)
    }

    @MainActor
    private func openBot(_ name: String, in app: XCUIApplication) {
        tap(find("bot-\(name)", in: app))
        let isOpen = find("botMenu", in: app).waitForExistence(timeout: 10)
        if !isOpen { capture("missing-chat-\(name)") }
        XCTAssertTrue(isOpen, "\(name) did not open")
    }

    // MARK: Screens

    @MainActor
    private func tour(_ language: String) {
        var app = launch(language: language)
        XCTAssertTrue(find("newBot", in: app).waitForExistence(timeout: 20))
        capture("\(language)-01-bots")
        openBot("Ada", in: app)
        capture("\(language)-02-lead")
        tap(find("delegation-Nova", in: app))
        XCTAssertTrue(find("allow", in: app).waitForExistence(timeout: 10))
        capture("\(language)-03-chat")

        app = launch(language: language)
        openBot("Atlas", in: app)
        tap(find("review", in: app))
        XCTAssertTrue(find("createPR", in: app).waitForExistence(timeout: 10))
        capture("\(language)-04-changes")

        app = launch(language: language)
        tap(find("newBot", in: app))
        XCTAssertTrue(find("botName", in: app).waitForExistence(timeout: 10))
        capture("\(language)-05-new-bot")
        tap(find("botFiles", in: app))
        XCTAssertTrue(find("file-AGENT.md", in: app).waitForExistence(timeout: 10))
        capture("\(language)-06-files")
        tap(find("file-AGENT.md", in: app))
        XCTAssertTrue(find("fileText", in: app).waitForExistence(timeout: 10))
        capture("\(language)-07-agent-md")

        app = launch(language: language)
        openTab(1, in: app, language: language)
        capture("\(language)-08-tasks")
        openTab(2, in: app, language: language)
        capture("\(language)-09-projects")
        tap(find("project-Shop", in: app))
        XCTAssertTrue(find("openPreview", in: app).waitForExistence(timeout: 10))
        capture("\(language)-10-project")
        openTab(3, in: app, language: language)
        capture("\(language)-11-devices")
        tap(app.segmentedControls.buttons.element(boundBy: 1))
        capture("\(language)-12-tools")

        app = launch(language: language)
        tap(find("settings", in: app))
        capture("\(language)-13-settings")

        _ = launch(language: language, showWelcome: true)
        capture("\(language)-14-welcome")
    }

    @MainActor func testTourEnglish() { tour("en") }
    @MainActor func testTourChinese() { tour("zh-Hans") }
    @MainActor func testTourMalay() { tour("ms") }

    // MARK: Flows

    @MainActor
    func testEditedFileIsKeptAfterRelaunch() {
        var app = launch()
        openBot("Nova", in: app)
        tap(find("botMenu", in: app))
        tap(app.buttons["Files"])
        tap(find("file-SOUL.md", in: app))
        let editor = find("fileText", in: app)
        tap(editor)
        capture("flow-editing")
        editor.typeText("Zebra rule ")
        // The last letters can still be on their way when typeText returns.
        let typed = expectation(for: NSPredicate(format: "value CONTAINS 'Zebra rule'"), evaluatedWith: editor)
        let result = XCTWaiter().wait(for: [typed], timeout: 10)
        capture("flow-edited")
        XCTAssertEqual(result, .completed, "Typed text is wrong: \((editor.value as? String ?? "").debugDescription)")
        goBack(in: app)
        XCTAssertTrue(find("file-SOUL.md", in: app).waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 1)
        app.terminate()

        app = launch(keepData: true)
        openBot("Nova", in: app)
        tap(find("botMenu", in: app))
        tap(app.buttons["Files"])
        tap(find("file-SOUL.md", in: app))
        let saved = find("fileText", in: app)
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        capture("flow-reopened")
        XCTAssertTrue((saved.value as? String ?? "").contains("Zebra rule"), "Text was not kept: \(saved.value ?? "")")
    }

    @MainActor
    func testAddOwnFile() {
        let app = launch()
        openBot("Nova", in: app)
        tap(find("botMenu", in: app))
        tap(app.buttons["Files"])
        tap(find("addFile", in: app))
        tap(app.buttons["New File"])
        let field = app.alerts.textFields.firstMatch
        tap(field)
        field.typeText("STYLE")
        tap(app.alerts.buttons["Create"])
        XCTAssertTrue(find("file-STYLE.md", in: app).waitForExistence(timeout: 5))
    }

    @MainActor
    func testApproveCreateAndMergePullRequest() {
        let app = launch()
        openBot("Nova", in: app)
        expectNoTabBar(in: app)
        tap(find("allow", in: app))
        tap(find("review", in: app))
        tap(find("createPR", in: app))
        XCTAssertTrue(app.staticTexts["Pull request created"].waitForExistence(timeout: 5))
        XCTAssertTrue(find("createPR", in: app).waitForNonExistence(timeout: 5))
        XCTAssertTrue(find("botMenu", in: app).waitForExistence(timeout: 5))
        capture("flow-pr-created")
        // The conversation keeps the tab bar hidden after a page above it closes.
        expectNoTabBar(in: app)
        if UIDevice.current.userInterfaceIdiom == .phone {
            goBack(in: app)
            XCTAssertTrue(find("newBot", in: app).waitForExistence(timeout: 5))
            capture("flow-back-to-bots")
        }
        openTab(2, in: app)
        tap(find("project-Shop", in: app))
        tap(find("pr-42", in: app))
        capture("flow-pull-request")
        tap(find("merge", in: app))
        tap(app.buttons.matching(NSPredicate(format: "label == 'Merge' AND identifier != 'merge'")).firstMatch)
        XCTAssertTrue(app.staticTexts["Merged"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLeadHandsWorkToTheTeam() {
        let app = launch()
        openBot("Ada", in: app)
        let field = find("messageField", in: app)
        tap(field)
        field.typeText("Polish the footer")
        tap(find("send", in: app))
        XCTAssertTrue(find("delegation-Atlas", in: app).waitForExistence(timeout: 10))
        capture("flow-delegated")
    }

    @MainActor
    func testSendThenStop() {
        let app = launch()
        openBot("Atlas", in: app)
        let field = find("messageField", in: app)
        tap(field)
        field.typeText("Fix the footer")
        tap(find("send", in: app))
        XCTAssertTrue(app.staticTexts["Fix the footer"].waitForExistence(timeout: 5))
        tap(find("stop", in: app))
        XCTAssertTrue(find("send", in: app).waitForExistence(timeout: 5))
        capture("flow-stopped")
    }

    @MainActor
    func testLiveActivity() {
        let app = launch()
        openBot("Atlas", in: app)
        let field = find("messageField", in: app)
        tap(field)
        field.typeText("Fix the footer")
        tap(find("send", in: app))
        XCTAssertTrue(find("stop", in: app).waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 5)
        capture("flow-live-activity")
    }

    @MainActor
    func testCreateBot() {
        let app = launch()
        tap(find("newBot", in: app))
        let save = find("saveBot", in: app)
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        for (id, text) in [("botName", "Zed"), ("botRole", "Writes docs")] {
            let field = find(id, in: app)
            tap(field)
            field.typeText(text)
        }
        tap(save)
        XCTAssertTrue(find("messageField", in: app).waitForExistence(timeout: 5))
        capture("flow-empty-chat")
    }

    /// Every tap on a row has to open its page.
    @MainActor
    func testRowsAlwaysOpen() {
        let app = launch()
        for name in ["Nova", "Atlas", "Nova", "Iris"] {
            openBot(name, in: app)
            if UIDevice.current.userInterfaceIdiom == .phone {
                goBack(in: app)
                XCTAssertTrue(find("newBot", in: app).waitForExistence(timeout: 5))
            }
        }
        openTab(3, in: app)
        tap(app.segmentedControls.buttons["Tools"])
        for name in ["Gmail", "Slack"] {
            tap(find("tool-\(name)", in: app))
            tap(find("toggleTool", in: app))
            XCTAssertTrue(find("toggleTool", in: app).waitForNonExistence(timeout: 5))
        }
    }

    @MainActor
    func testConnectDeviceAndTool() {
        let app = launch()
        openTab(3, in: app)
        tap(find("connectDevice", in: app))
        let field = app.textFields["pairingCode"]
        tap(field)
        field.typeText("123456")
        tap(find("connect", in: app))
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["New Computer"].waitForExistence(timeout: 5))
        tap(app.segmentedControls.buttons["Tools"])
        tap(find("tool-Gmail", in: app))
        tap(find("toggleTool", in: app))
        XCTAssertTrue(find("tool-Gmail", in: app).waitForExistence(timeout: 5))
        capture("flow-tools")
    }

    @MainActor
    func testPreviewAndSource() {
        let app = launch()
        openTab(2, in: app)
        tap(find("project-Shop", in: app))
        tap(find("openPreview", in: app))
        XCTAssertTrue(app.webViews.staticTexts["Checkout"].waitForExistence(timeout: 20))
        capture("flow-preview")
        goBack(in: app)
        app.swipeUp()
        tap(find("node-package.json", in: app))
        XCTAssertTrue(find("askAboutFile", in: app).waitForExistence(timeout: 5))
        capture("flow-source")
    }

    @MainActor
    func testAddRoutineAndSearch() {
        let app = launch()
        openTab(1, in: app)
        tap(app.segmentedControls.buttons["Routines"])
        tap(find("newRoutine", in: app))
        let field = find("routineTitle", in: app)
        tap(field)
        field.typeText("Weekly backup")
        tap(find("saveRoutine", in: app))
        XCTAssertTrue(app.staticTexts["Weekly backup"].waitForExistence(timeout: 5))
        capture("flow-routines")

        openTab(4, in: app)
        capture("flow-search-tab")
        let search = app.searchFields.firstMatch
        tap(search)
        search.typeText("Iris")
        XCTAssertTrue(app.staticTexts["Iris"].waitForExistence(timeout: 5))
        capture("flow-search")
    }
}
