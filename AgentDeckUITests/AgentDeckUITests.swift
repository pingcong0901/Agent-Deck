import XCTest

/// Walks through the main flows. Screenshots are attached to the test result.
final class AgentDeckUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(language: String = "en", showWelcome: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-hasSeenWelcome", showWelcome ? "NO" : "YES", "-requireFaceID", "NO"]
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
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing \(element)", file: file, line: line)
        element.tap()
    }

    @MainActor
    private func tour(_ language: String) {
        let app = launch(language: language)
        XCTAssertTrue(app.buttons["newBot"].waitForExistence(timeout: 20))
        capture("\(language)-1-bots")
        tap(app.buttons["bot-Nova"])
        XCTAssertTrue(app.buttons["allow"].waitForExistence(timeout: 10))
        capture("\(language)-2-chat")
        tap(app.navigationBars.buttons.element(boundBy: 0))
        tap(app.buttons["bot-Atlas"])
        tap(app.buttons["review"])
        XCTAssertTrue(app.buttons["createPR"].waitForExistence(timeout: 10))
        capture("\(language)-3-changes")
        app.terminate()

        let second = launch(language: language)
        tap(second.buttons["newBot"])
        capture("\(language)-4-new-bot")
        second.terminate()

        let third = launch(language: language)
        tap(third.tabBars.buttons.element(boundBy: 1))
        capture("\(language)-5-tasks")
        tap(third.tabBars.buttons.element(boundBy: 2))
        capture("\(language)-6-devices")
        tap(third.buttons["connectDevice"])
        capture("\(language)-7-pair")
        third.terminate()

        let fourth = launch(language: language)
        tap(fourth.buttons["settings"])
        capture("\(language)-8-settings")
        fourth.terminate()

        _ = launch(language: language, showWelcome: true)
        capture("\(language)-9-welcome")
    }

    @MainActor func testTourEnglish() { tour("en") }
    @MainActor func testTourChinese() { tour("zh-Hans") }
    @MainActor func testTourMalay() { tour("ms") }

    @MainActor
    func testApproveThenCreatePullRequest() {
        let app = launch()
        tap(app.buttons["bot-Nova"])
        tap(app.buttons["allow"])
        tap(app.buttons["review"])
        tap(app.buttons["createPR"])
        XCTAssertTrue(app.staticTexts["Pull request created"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSendThenStop() {
        let app = launch()
        tap(app.buttons["bot-Atlas"])
        let field = app.descendants(matching: .any)["messageField"].firstMatch
        tap(field)
        field.typeText("Fix the footer")
        tap(app.buttons["send"])
        XCTAssertTrue(app.staticTexts["Fix the footer"].waitForExistence(timeout: 5))
        tap(app.buttons["stop"])
        XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
        capture("flow-stopped")
    }

    @MainActor
    func testCreateBot() {
        let app = launch()
        tap(app.buttons["newBot"])
        XCTAssertTrue(app.buttons["saveBot"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["saveBot"].isEnabled)
        for (id, text) in [("botName", "Zed"), ("botRole", "Writes docs"), ("botFolder", "~/docs")] {
            let field = app.descendants(matching: .any)[id].firstMatch
            tap(field)
            field.typeText(text)
        }
        tap(app.buttons["saveBot"])
        tap(app.buttons["bot-Zed"])
        XCTAssertTrue(app.descendants(matching: .any)["messageField"].firstMatch.waitForExistence(timeout: 5))
        capture("flow-empty-chat")
    }

    @MainActor
    func testPairDevice() {
        let app = launch()
        tap(app.tabBars.buttons["Devices"])
        tap(app.buttons["connectDevice"])
        let field = app.textFields["pairingCode"]
        tap(field)
        field.typeText("123456")
        tap(app.buttons["connect"])
        XCTAssertTrue(app.staticTexts["New Computer"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAddRoutineAndSearch() {
        let app = launch()
        tap(app.tabBars.buttons["Tasks"])
        tap(app.buttons["Routines"])
        tap(app.buttons["newRoutine"])
        let field = app.descendants(matching: .any)["routineTitle"].firstMatch
        tap(field)
        field.typeText("Weekly backup")
        tap(app.buttons["saveRoutine"])
        XCTAssertTrue(app.staticTexts["Weekly backup"].waitForExistence(timeout: 5))
        capture("flow-routines")

        tap(app.tabBars.buttons["Search"])
        let search = app.searchFields.firstMatch
        tap(search)
        search.typeText("Iris")
        XCTAssertTrue(app.staticTexts["Iris"].waitForExistence(timeout: 5))
        capture("flow-search")
    }
}
