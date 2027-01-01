import notify
import XCTest

/// A menu whose app names no heights rests at half the screen where its rows are few, and is full else.
@MainActor
extension TrailLogTaps {
    func testAShortMenuComesUpLowAtOnceAndARowThatComesLaterLeavesItThere() {
        throwaway() // TRIAL
        continueAfterFailure = true // TRIAL: a late reading doesn't keep the rest from being tried
        let app = launched(["-TrailLogRows", "3"], environment: sheetEnvironment)
        expectSheet(isLow: true, in: app, "short-3")
        XCTAssertEqual(menuIsModal(), "yes", "low, and the app behind is not live")
        let counted = app.staticTexts["menu.counted"]
        XCTAssertEqual(counted.label, "appeared 1, ran 1")

        // Three rows more, six in all: the first count holds.
        let bar = app.navigationBars["Debug"]
        let low = bar.frame.minY
        app.buttons["menu.addRows"].tap()
        XCTAssertTrue(app.staticTexts["Row 4"].waitForExistence(timeout: 5))
        pause()
        XCTAssertEqual(bar.frame.minY, low, accuracy: 2)

        pullUp(app, "Debug")
        XCTAssertLessThan(bar.frame.minY, app.frame.height * 0.2, "it can be dragged to full")

        // The next opening counts again.
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        expectSheet(isLow: false, in: app, "short-3-again-with-6")
    }

    func testFourRowsAndNoRowsComeUpLow() {
        throwaway() // TRIAL
        continueAfterFailure = true // TRIAL: the sheet with no rows is read too
        for arguments in [["-TrailLogRows", "4"], ["-TrailLogNoRows", "YES"]] {
            let app = launched(arguments, environment: sheetEnvironment)
            expectSheet(isLow: true, in: app, "short\(arguments.joined())")
        }
    }

    func testAMenuThatIsNotShortComesUpFull() {
        let largest = [
            "-TrailLogRows", "3",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ]
        let named = ["-TrailLogRows", "3", "-TrailLogNamesLarge", "YES"]
        for (name, arguments) in [("five", ["-TrailLogRows", "5"]), ("largest-text", largest), ("named", named)] {
            let app = launched(arguments, environment: sheetEnvironment)
            expectSheet(isLow: false, in: app, "full-\(name)")
            if name == "five" {
                XCTAssertEqual(app.staticTexts["menu.counted"].label, "appeared 1, ran 1")
            }
        }

        // Trail Log's own long menu: full, and a drag scrolls it.
        let app = launched([], environment: sheetEnvironment)
        expectSheet(isLow: false, in: app, "full-long")
        let bar = app.navigationBars["Debug"]
        let full = bar.frame.minY
        // A row far enough down to be on the screen after the drag too.
        let row = app.buttons["menu.removeAllTrips"]
        let before = row.frame.minY
        drag(app, from: 0.8, to: 0.6)
        XCTAssertEqual(bar.frame.minY, full, accuracy: 2)
        XCTAssertLessThan(row.frame.minY, before - 50)
    }

    /// Every short menu is low: typing in one, with the keyboard up, and a screen pushed from it and back.
    func testTypingAndAPushedScreenInALowMenu() {
        let app = launched("-TrailLogRows", "4")
        openByShake(app)
        let field = app.textFields["menu.shortField"]
        field.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10))
        field.typeText("abc")
        pause()
        picture("low-typing")
        // A keyboard that is there but not up would pass the look at the field below.
        XCTAssertLessThan(keyboard.frame.minY, app.frame.height * 0.8, "the keyboard is not up")
        XCTAssertTrue(field.isHittable)
        XCTAssertLessThanOrEqual(field.frame.maxY, keyboard.frame.minY)

        app.buttons["menu.shortLink"].tap()
        XCTAssertTrue(app.staticTexts["menu.shortPushed"].waitForExistence(timeout: 10))
        pause()
        picture("low-pushed")
        app.navigationBars["Pushed"].buttons.firstMatch.tap()

        XCTAssertTrue(app.buttons["menu.addRows"].waitForExistence(timeout: 10))
        pause()
        picture("low-back")
        XCTAssertEqual(field.value as? String, "abc")
        XCTAssertTrue(app.staticTexts["menu.counted"].exists)
    }

    private var sheetEnvironment: [String: String] {
        modalEnvironment.merging(["TRAIL_LOG_SHEET": NSTemporaryDirectory() + "sheet-top"]) { $1 }
    }

    /// Opens the menu, and holds the sheet to where it came to rest. A low one must never have been higher on its way
    /// there, as the app read it at every frame.
    private func expectSheet(isLow: Bool, in app: XCUIApplication, _ name: String) {
        openByShake(app)
        let file = NSTemporaryDirectory() + "sheet-top"
        try? FileManager.default.removeItem(atPath: file) // an older answer is no answer
        try? FileManager.default.removeItem(atPath: file + "-times") // TRIAL
        notify_post("TrailLog.saySheet")
        var answer = ""
        for _ in 1 ... 50 where answer.isEmpty {
            Thread.sleep(forTimeInterval: 0.1)
            answer = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
        }
        note("sheet-top-\(name)", "first, highest, last, frames, screen: \(answer)")
        note("sheet-times-\(name)", (try? String(contentsOfFile: file + "-times", encoding: .utf8)) ?? "none") // TRIAL
        picture("sheet-\(name)")

        let read = answer.split(separator: " ").compactMap { Double($0) }
        guard read.count == 5, read[3] > 0 else { return XCTFail("the sheet was not read: \(answer)") }
        let (highest, last, screen) = (read[1], read[2], read[4])
        if isLow {
            // Without this the reading could have begun where the sheet came to rest, and have seen nothing.
            XCTAssertGreaterThan(read[0], screen * 0.7, "\(name): not read from the foot of the screen: \(answer)")
            XCTAssertGreaterThan(highest, screen * 0.35, "\(name): higher than half the screen: \(answer)")
        } else {
            XCTAssertLessThan(last, screen * 0.2, "\(name): not at the full height: \(answer)")
        }
    }
}
