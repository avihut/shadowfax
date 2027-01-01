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
        // TRIAL on iOS 26.0: after a start that is not the test's, with the windows written down at each step, and
        // a wrong count doesn't stop the test, so that the second opening runs too.
        throwaway()
        continueAfterFailure = true
        let app = launched([], environment: modalEnvironment.merging(["TRAIL_LOG_WINDOWS": windowsFile]) { $1 })
        let windows = app.windows.count

        for opening in 1 ... 2 {
            sayWindows(app, "\(opening)-1-before")
            shake()
            XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.navigationBars["Debug"].exists)
            XCTAssertTrue(app.buttons["menu.loadSampleTrips"].exists)
            XCTAssertEqual(menuIsModal(), "yes", "an ordinary menu")
            // The menu's own window has to be counted while it is up, or a count of none later says nothing.
            XCTAssertEqual(sayWindows(app, "\(opening)-2-up"), "windows of ours: 1, shown: 1")

            app.buttons["menu.close"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
            XCTAssertEqual(app.windows.count, windows)
            let closed = sayWindows(app, "\(opening)-3-closed")
            XCTAssertTrue(closed.hasSuffix(", shown: 0"), "a window of ours is shown after closing: \(closed)")
            Thread.sleep(forTimeInterval: 2)
            XCTAssertEqual(sayWindows(app, "\(opening)-4-two-seconds-later"), "windows of ours: 0, shown: 0")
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

    /// The package's words reach the screen in the second way's test configuration, where only a linker flag links
    /// it and no bundle of its own is copied. The heading is the package's English. The line under it is Trail Log's
    /// own, from its `Shadowfax.xcstrings`, in place of the package's.
    @MainActor
    func testAMenuWithNoRowsSaysSo() {
        let app = launched("-TrailLogNoRows", "YES")

        shake()

        XCTAssertTrue(app.staticTexts["No rows yet"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Trail Log has put no rows in its menu."].exists)
        XCTAssertTrue(app.navigationBars["Debug"].exists)
        pause() // for the sheet to come to rest
        picture("menu-no-rows")
        // The grey of a list, as with rows: not white.
        XCTAssertLessThan(brightnessUnderTheRows(), 0.98)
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
    /// Nothing of the package keeps waking the app while the menu is closed, attached and never opened, or closed
    /// again. The app notes when its main run loop wakes over twenty seconds, and this test only sleeps meanwhile,
    /// since every question it asks wakes the app. A quiet app wakes by chance too, but leaves long stretches alone,
    /// where a timer cuts every stretch to its own length. So each must have 3 seconds or more without a wake, and
    /// the app with a timer of one a second, under 1.5. The app with no menu is only noted, to compare.
    ///
    /// It sees what repeats faster than about every 3 seconds. It can't see anything slower, work on another thread,
    /// an observer that is never called, or work done once and over before the counting starts.
    ///
    /// The count is asked for without a press, and does not wait for the app to be quiet first: what still draws 10 s
    /// after the closing, by 60 wakes or more in one second of the 20, is red. What is over sooner passes.
    func testNothingWakesTheAppWhileTheMenuIsClosed() {
        let noMenu = wakes(launched("-TrailLogWakes", "YES", "-TrailLogNoMenu", "YES"), count: 1)

        let app = launched("-TrailLogWakes", "YES")
        let neverOpened = wakes(app, count: 1)

        openByShake(app)
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        let closedAgain = wakes(app, count: 2)

        let withATimer = wakes(launched(
            "-TrailLogWakes", "YES", "-TrailLogNoMenu", "YES", "-TrailLogWakesControl", "YES",
        ), count: 1)

        note("wakes", """
        no menu: \(noMenu.report)
        never opened: \(neverOpened.report)
        closed again: \(closedAgain.report)
        no menu with a timer: \(withATimer.report)
        """)
        // In tenths of a second, and -1 where there is no result.
        XCTAssertGreaterThanOrEqual(neverOpened.gap, 30)
        XCTAssertGreaterThanOrEqual(closedAgain.gap, 30)
        let both = neverOpened.report + "\n" + closedAgain.report
        XCTAssertFalse(both.contains("A STRETCH AT DRAWING RATE"), both)
        XCTAssertGreaterThanOrEqual(withATimer.gap, 0)
        XCTAssertLessThan(withATimer.gap, 15)
    }

    private func wakes(_ app: XCUIApplication, count: Int) -> (gap: Int, report: String) {
        let shown = app.staticTexts["trips.countWakes"]
        XCTAssertTrue(shown.waitForExistence(timeout: 10))
        // Asked for by a notification, as the shake is sent, and not by a press: after a press of a glass button the
        // app can go on drawing for many seconds, without the package too.
        notify_post("TrailLog.countWakes")
        Thread.sleep(forTimeInterval: 36) // 10 s for the app to settle, 20 s of counting, and some to spare
        let report = shown.label
        // "count 2: gap 31 tenths, …": an older count, or none, is no result.
        let words = report.split(separator: " ")
        let isThisOne = words.count > 3 && words[0] == "count" && words[1] == "\(count):" && words[2] == "gap"
        return (isThisOne ? Int(words[3]) ?? -1 : -1, report)
    }
}

/// What every class of tap tests shares.
@MainActor
extension XCTestCase {
    func openByShake(_ app: XCUIApplication) {
        shake()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause() // for the sheet to come to rest
    }

    /// How light the screen is near its foot, under the rows, where the menu shows only its background: from 0,
    /// black, to 1, white.
    func brightnessUnderTheRows() -> Double {
        guard let screen = XCUIScreen.main.screenshot().image.cgImage,
              let spot = screen.cropping(to: CGRect(
                  x: screen.width / 30, // the margin, never a row, and inside a low sheet's edge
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
    func note(_ name: String, _ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("NOTE \(name): \(text)")
    }

    /// Keeps a picture of the screen with the test's results, to be looked at.
    func picture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Waits for `predicate` to hold of `element`, and looks once more when the time is up, as XCTest's own waits do: a
    /// look that used up the time, on a runner that stands still, isn't counted. An element that isn't there is a no.
    func holds(_ predicate: NSPredicate, of element: XCUIElement, within seconds: TimeInterval) -> Bool {
        let expected = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expected], timeout: seconds) == .completed
            || element.exists && predicate.evaluate(with: element)
    }

    func says(_ element: XCUIElement, _ text: String) -> Bool {
        // Long, since a runner that stands still can spend seconds on one look. It ends at the first yes.
        holds(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text), of: element, within: 20)
    }

    /// Trail Log in English whatever the simulator's language, since the tests read its words.
    func launched(_ arguments: String...) -> XCUIApplication {
        launched(arguments)
    }

    func launched(_ arguments: [String], environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = environment
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + arguments
        app.launch()
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 30))
        return app
    }
}
