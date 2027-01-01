import notify
import XCTest

/// A menu whose app names no heights rests at half the screen where its rows are few, and is full else.
@MainActor
extension TrailLogTaps {
    func testAShortMenuComesUpLowAtOnceAndARowThatComesLaterLeavesItThere() {
        let app = launched(["-TrailLogRows", "3"], environment: sheetEnvironment)
        let openings = expectSheet(isLow: true, in: app, "short-3")
        XCTAssertEqual(menuIsModal(), "yes", "low, and the app behind is not live")
        let counted = app.staticTexts["menu.counted"]
        XCTAssertEqual(counted.label, "appeared \(openings), ran \(openings)", "once for each opening")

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

    /// Opens the menu, and holds the sheet to where it came to rest. The app reads a low one at every frame of its way
    /// there. On a busy Mac it can begin late, with the sheet already far up, and has then not seen the way before:
    /// the menu is closed and opened anew, three openings at the most.
    ///
    /// - Returns: How often the menu was opened.
    @discardableResult
    private func expectSheet(isLow: Bool, in app: XCUIApplication, _ name: String) -> Int {
        var late: [String] = []
        for opening in 1 ... 3 {
            if opening > 1 {
                app.buttons["menu.close"].tap()
                XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
                pause()
            }
            let ownName = opening == 1 ? name : "\(name)-opening-\(opening)"
            let answer = openAndRead(app, ownName)
            let read = answer.split(separator: " ").compactMap { Double($0) }
            guard read.count == 5, read[3] > 0 else {
                XCTFail("\(ownName): the sheet was not read: \(answer)")
                return opening
            }
            guard isLow else {
                XCTAssertLessThan(read[2], read[4] * 0.2, "\(name): not at the full height: \(answer)")
                return opening
            }
            switch lowOpening(first: read[0], highest: read[1], last: read[2], screen: read[4]) {
            case .good:
                return opening
            case .late:
                note("late-\(ownName)", "the reading began late: \(answer)")
                late.append(answer)
            case let .fault(what):
                XCTFail("\(ownName): \(what): \(answer)")
                return opening
            }
        }
        XCTFail("\(name): not read from the foot of the screen in three openings: \(late.joined(separator: ", "))")
        return late.count
    }

    /// One opening by a shake: what the app read of the sheet's way, kept with a picture under `name`.
    private func openAndRead(_ app: XCUIApplication, _ name: String) -> String {
        openByShake(app)
        let file = NSTemporaryDirectory() + "sheet-top"
        try? FileManager.default.removeItem(atPath: file) // an older answer is no answer
        notify_post("TrailLog.saySheet")
        var answer = ""
        for _ in 1 ... 50 where answer.isEmpty {
            Thread.sleep(forTimeInterval: 0.1)
            answer = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
        }
        note("sheet-top-\(name)", "first, highest, last, frames, screen: \(answer)")
        picture("sheet-\(name)")
        return answer
    }
}

// What follows needs neither XCTest nor UIKit, so that it can be compiled by itself and fed made-up openings.

/// What one opening of a low menu was: as it should be, read too late to say, or wrong.
enum LowOpening: Equatable {
    case good, late
    case fault(String)
}

/// Judges the top edge of a low menu's sheet as first read, at its highest and as last read, on a screen of the height
/// `screen`, all in points from the top: a smaller number is higher up. A fault is a fault however late the reading
/// began.
func lowOpening(first: Double, highest: Double, last: Double, screen: Double) -> LowOpening {
    if highest <= screen * 0.35 {
        return .fault("higher than half the screen")
    }
    if last <= screen * 0.4 || last >= screen * 0.55 {
        return .fault("not at rest at half the screen")
    }
    if highest < last - 2 {
        return .fault("higher on its way than where it came to rest")
    }
    // Without this the reading could have begun where the sheet came to rest, and have seen nothing.
    return first > screen * 0.7 ? .good : .late
}
