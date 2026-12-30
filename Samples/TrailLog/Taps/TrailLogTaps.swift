import notify
import XCTest

final class TrailLogTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testOpensOnTheTrips() {
        let app = launched()

        XCTAssertTrue(app.navigationBars["Trips"].exists)
        XCTAssertTrue(app.buttons["trips.row.1"].exists)
    }

    @MainActor
    func testATripRowOpensThatTripAndBackReturns() {
        let app = launched()

        app.buttons["trips.row.3"].tap()
        XCTAssertTrue(app.navigationBars["Quillwort Marsh"].waitForExistence(timeout: 5))

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAShakeOpensTheMenuAndCloseLeavesNoWindowBehind() {
        let app = launched()
        let windows = app.windows.count

        for _ in 1 ... 2 {
            shake()
            XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.navigationBars["Debug"].exists)
            XCTAssertTrue(app.buttons["menu.loadSampleTrips"].exists)

            app.buttons["menu.close"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
            XCTAssertEqual(app.windows.count, windows)
        }
    }

    @MainActor
    func testASecondShakeNeverStacksASecondMenu() {
        let app = launched()

        shake()
        shake() // while it is still coming up
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        shake() // once it is up
        pause()
        XCTAssertEqual(app.buttons.matching(identifier: "menu.close").count, 1)

        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
    }

    @MainActor
    func testRowsReadTheStoreAskBeforeTheyActAndFollowTheApp() {
        let app = launched()
        shake()

        let remove = app.buttons["menu.removeAllTrips"]
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        XCTAssertTrue(says(remove, "5"))
        remove.tap()
        let confirm = app.buttons["menu.removeAllTrips.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        shake() // while a row's own question is up
        pause()
        XCTAssertLessThanOrEqual(app.buttons.matching(identifier: "menu.close").count, 1)
        XCTAssertTrue(confirm.exists)
        confirm.tap()
        // The count is a value of the app's in the environment: its change reaches the open menu.
        XCTAssertTrue(says(remove, "0"))
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["trips.row.1"].waitForNonExistence(timeout: 10))

        shake()
        XCTAssertTrue(app.buttons["menu.loadSampleTrips"].waitForExistence(timeout: 10))
        app.buttons["menu.loadSampleTrips"].tap()
        XCTAssertTrue(says(remove, "5"))
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["trips.row.1"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testWithNoShakeListedOnlyTheAppsButtonOpensTheMenu() {
        let app = launched("-TrailLogNoShake", "YES")

        shake()
        XCTAssertFalse(app.buttons["menu.close"].waitForExistence(timeout: 3))

        app.buttons["trips.openMenu"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
    }

    @MainActor
    func testAMenuWithNoRowsSaysSo() {
        let app = launched("-TrailLogNoRows", "YES")

        shake()

        XCTAssertTrue(app.staticTexts["No rows yet"].waitForExistence(timeout: 10))
        picture("menu-no-rows")
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.staticTexts["No rows yet"].waitForNonExistence(timeout: 10))
    }

    @MainActor
    func testPicturesInLightAndThenDarkWhileTheMenuIsOpen() {
        addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = .light }
        XCUIDevice.shared.appearance = .light
        let app = launched()
        openByShake(app)
        picture("menu-light")

        XCUIDevice.shared.appearance = .dark
        pause()
        picture("menu-dark")
    }

    @MainActor
    func testPictureAtTheLargestTextSize() {
        let app = launched("-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL")
        openByShake(app)

        XCTAssertTrue(app.buttons["menu.close"].isHittable)
        XCTAssertTrue(app.buttons["menu.loadSampleTrips"].isHittable)
        picture("menu-largest-text")
    }

    @MainActor
    func testPictureRightToLeft() {
        let app = launched("-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES")
        openByShake(app)

        // The close button is at the end of the bar, which is the left here.
        XCTAssertLessThan(app.buttons["menu.close"].frame.midX, app.frame.midX)
        picture("menu-right-to-left")
    }

    @MainActor
    func testTheMenuOpensOverASheetAndLeavesItThere() {
        opensOver("sheet", button: { $0.buttons["over.done"] })
    }

    @MainActor
    func testTheMenuOpensOverAFullScreenCoverAndLeavesItThere() {
        opensOver("cover", button: { $0.buttons["over.done"] })
    }

    @MainActor
    func testTheMenuOpensOverAnAlertAndLeavesItThere() {
        opensOver("alert", button: { $0.alerts.buttons["OK"] })
    }

    @MainActor
    private func opensOver(_ over: String, button: (XCUIApplication) -> XCUIElement) {
        let app = launched("-TrailLogOver", over)
        let under = button(app)
        XCTAssertTrue(under.waitForExistence(timeout: 10))

        shake()
        let close = app.buttons["menu.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap() // a tap reaches it only if the menu is on top
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))

        XCTAssertTrue(under.exists)
        under.tap()
        XCTAssertTrue(under.waitForNonExistence(timeout: 10))
    }

    @MainActor
    private func openByShake(_ app: XCUIApplication) {
        shake()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause() // for the sheet to come to rest
    }

    /// Keeps a picture of the screen with the test's results, to be looked at.
    @MainActor
    private func picture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// A shake as the Simulator's menu sends it. The test runner is inside the simulator, so this reaches the
    /// app in front.
    private func shake() {
        notify_post("com.apple.UIKit.SimulatorShake")
    }

    /// Time for something that must not happen to have happened.
    private func pause() {
        _ = XCTWaiter.wait(for: [expectation(description: "a pause")], timeout: 1.5)
    }

    @MainActor
    private func says(_ element: XCUIElement, _ text: String) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        let expected = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expected], timeout: 5) == .completed
    }

    /// Trail Log in English whatever the simulator's language, since the tests read its words.
    @MainActor
    private func launched(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + arguments
        app.launch()
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 30))
        return app
    }
}
