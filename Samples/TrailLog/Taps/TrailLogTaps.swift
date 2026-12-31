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
    func testAShakeWhileATextFieldIsBeingEditedLosesNoText() {
        let app = launched("-TrailLogField", "YES")
        let field = app.textFields["trips.field"]
        field.tap()
        field.typeText("abc")

        shake()

        // The menu opens. iOS may ask to undo the typing as well, and the results say whether it did.
        let close = app.buttons["menu.close"]
        let opened = close.waitForExistence(timeout: 10)
        let asked = app.alerts.firstMatch.exists
        let question = asked ? app.alerts.firstMatch.label : "none"
        note("shake-while-typing", "menu opened: \(opened), system question: \(question)")
        picture("shake-while-typing")
        XCTAssertTrue(opened)

        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        if app.alerts.firstMatch.waitForExistence(timeout: 2) {
            note("shake-while-typing-after", "a system question was up after the menu: \(app.alerts.firstMatch.label)")
            app.alerts.buttons["Cancel"].tap()
        }
        XCTAssertEqual(field.value as? String, "abc")
    }

    @MainActor
    func testARowReadsAndWritesTheAppsSwiftDataStore() {
        let app = launched("-TrailLogData", "YES")
        openByShake(app)

        let keep = app.buttons["menu.keepNote"]
        XCTAssertTrue(says(keep, "0"))
        keep.tap()
        XCTAssertTrue(says(keep, "1"))

        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        openByShake(app)
        XCTAssertTrue(says(keep, "1"))
    }

    @MainActor
    func testNothingOfTheSheetAndItsRowsIsLeftAfterClose() {
        let app = launched("-TrailLogLeft", "YES")
        openByShake(app)
        // The row's state and view, the sheet and the menu's window: all counted while they are there.
        XCTAssertTrue(says(app.staticTexts["menu.held"], "4"))

        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))

        // UIKit lets go of them in its own time, so ask a few times.
        let count = app.buttons["trips.countLeft"]
        for _ in 1 ... 5 where !count.label.hasSuffix(" 0") {
            pause()
            count.tap()
        }
        XCTAssertTrue(says(count, "Left: 0"), count.label)
    }

    @MainActor
    func testTheMenuFollowsTheAppIntoTheDarkWhileItIsOpen() {
        let app = launched("-TrailLogCanTurnDark", "YES")
        openByShake(app)
        picture("menu-light")
        XCTAssertGreaterThan(brightnessUnderTheRows(), 0.8)

        app.buttons["menu.turnDark"].tap()
        pause()
        // Still the menu: the app's own dark screen would pass the check below too.
        XCTAssertTrue(app.buttons["menu.close"].exists)
        picture("menu-dark")
        XCTAssertLessThan(brightnessUnderTheRows(), 0.3)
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
}

/// What runs while the menu is closed.
@MainActor
extension TrailLogTaps {
    /// Nothing of the package wakes the app while the menu is closed, attached and never opened, or closed again.
    /// The app counts how often its main run loop wakes in ten quiet seconds, and this test only sleeps meanwhile,
    /// since every question it asks wakes the app. The measure of a quiet app is the same app with no menu attached.
    /// That app with a timer of one a second is counted too, so the count is known to see as little as that.
    ///
    /// It can't see a timer slower than about one in two seconds, work on another thread, an observer that is never
    /// called, or work done once and over before the counting starts.
    func testNothingWakesTheAppWhileTheMenuIsClosed() {
        let quiet = wakes(launched("-TrailLogWakes", "YES", "-TrailLogNoMenu", "YES"))

        let app = launched("-TrailLogWakes", "YES")
        let neverOpened = wakes(app)

        openByShake(app)
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        let closedAgain = wakes(app)

        let withATimer = wakes(launched(
            "-TrailLogWakes", "YES", "-TrailLogNoMenu", "YES", "-TrailLogWakesControl", "YES",
        ))

        note("wakes", """
        no menu: \(quiet), never opened: \(neverOpened), closed again: \(closedAgain), \
        no menu with a timer: \(withATimer)
        """)
        XCTAssertLessThanOrEqual(neverOpened, quiet + 5)
        XCTAssertLessThanOrEqual(closedAgain, quiet + 5)
        XCTAssertGreaterThan(withATimer, quiet + 5)
    }

    private func wakes(_ app: XCUIApplication) -> Int {
        let button = app.buttons["trips.countWakes"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        Thread.sleep(forTimeInterval: 17)
        let count = Int(button.label.split(separator: " ").last ?? "") ?? -1
        XCTAssertGreaterThanOrEqual(count, 0, "no count: \(button.label)")
        return count
    }
}

/// What the tests share.
extension TrailLogTaps {
    @MainActor
    private func openByShake(_ app: XCUIApplication) {
        shake()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause() // for the sheet to come to rest
    }

    /// How light the screen is near its foot, under the rows, where the menu shows only its background: from 0,
    /// black, to 1, white.
    @MainActor
    private func brightnessUnderTheRows() -> Double {
        guard let screen = XCUIScreen.main.screenshot().image.cgImage,
              let spot = screen.cropping(to: CGRect(
                  x: screen.width / 2,
                  y: screen.height * 9 / 10,
                  width: 1,
                  height: 1,
              ))
        else {
            XCTFail("no picture of the screen")
            return -1
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        pixel.withUnsafeMutableBytes { bytes in
            let context = CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            )
            context?.draw(spot, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return pixel.prefix(3).reduce(0) { $0 + Double($1) } / 765
    }

    /// Keeps a line with the test's results: something seen that the test doesn't hold the app to.
    @MainActor
    private func note(_ name: String, _ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("NOTE \(name): \(text)")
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
