import notify
import XCTest

/// The mends of V1.7, and the two rows of Trail Log's for a try on an iPhone.
final class MendTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }
}

@MainActor
extension MendTaps {
    func testCopiesOnAButtonAndOnALink() {
        let app = launched("-TrailLogMends", "YES", "-TrailLogPaste", "YES")
        openByShake(app)
        let paste = app.buttons["menu.paste"]

        for (row, copied) in [("menu.copiesButton", "from a button"), ("menu.copiesLink", "from a link")] {
            element(app, row).press(forDuration: 1.2)
            let copy = app.buttons["menu.copy"]
            XCTAssertTrue(copy.waitForExistence(timeout: 5), row)
            picture("copies-\(row)")
            copy.tap()
            XCTAssertTrue(copy.waitForNonExistence(timeout: 5), row)
            paste.tap()
            XCTAssertTrue(says(paste, copied), paste.label)
        }
        // The press was for the menu: the link was not opened.
        XCTAssertEqual(app.state, .runningForeground)
    }

    func testShareOnAFileThatIsGoneSaysSoOnTheRowAndOverTheApp() {
        let app = launched("-TrailLogMends", "YES")
        openByShake(app)
        app.buttons["menu.lose"].tap()
        let share = app.buttons["menu.lose.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 30))

        share.tap()

        XCTAssertTrue(app.staticTexts["The file is gone."].waitForExistence(timeout: 10))
        picture("file-gone")
        // The action runs again from there, and ends this time with the menu closed.
        app.buttons["menu.lose.retry"].tap()
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        let shareOverTheApp = app.buttons["menu.lose.alert.share"].firstMatch
        XCTAssertTrue(shareOverTheApp.waitForExistence(timeout: 30))
        shareOverTheApp.tap()
        XCTAssertTrue(app.staticTexts["The file is gone."].waitForExistence(timeout: 10))
        picture("file-gone-over-the-app")
        app.buttons["menu.lose.alert.ok"].firstMatch.tap()
    }

    /// A failure that comes while the menu is up is said over the app when the menu closes, unless its row had it in
    /// sight: scrolled away, wholly under the see-through title bar, or under a pushed screen. Scrolled back into
    /// sight after the ending, it counts as read. The action ends when the test says, so no clock decides.
    func testAnEndingOfARowOutOfSightIsSaidWhenTheMenuCloses() {
        let ways = ["under the bar", "under the bar and back", "scrolled away", "under a pushed screen", "in sight"]
        for way in ways {
            let app = launched("-TrailLogSlow", "YES", "-TrailLogFailWhenTold", "YES")
            openByShake(app)
            pressToFail(app, "menu.failLater")
            putAway(app, way)
            letItFail()
            if way == "under the bar and back" {
                bringBack(app)
            }
            picture("ended-\(way)")
            closeMenu(app, way)

            expectSaid(app, "menu.failLater", way != "in sight" && way != "under the bar and back", way)
        }
    }

    /// A row on a screen with its own list is in sight or under that screen's bar as one on the menu's own list is.
    func testAnEndingOnAPushedScreenIsSaidOnlyFromUnderItsBar() {
        for isUnder in [false, true] {
            let app = launched("-TrailLogSlow", "YES", "-TrailLogFailWhenTold", "YES")
            openByShake(app)
            app.buttons["menu.moreActions"].tap()
            XCTAssertTrue(app.navigationBars["More actions"].waitForExistence(timeout: 5))
            pause()
            pressToFail(app, "screen.failLater")
            if isUnder {
                slideUnderTheBar(app, "screen.failLater", "More actions")
            }
            letItFail()
            picture("ended-pushed-\(isUnder ? "under the bar" : "in sight")")
            app.navigationBars["More actions"].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Debug"].waitForExistence(timeout: 5))
            pause()
            closeMenu(app, "pushed")

            expectSaid(app, "screen.failLater", isUnder, "on a pushed screen")
        }
    }

    /// A low menu has the same bar, further down the screen.
    func testAnEndingOnALowMenuIsSaidOnlyFromUnderItsBar() {
        for isUnder in [false, true] {
            let app = launched("-TrailLogSlow", "YES", "-TrailLogFailWhenTold", "YES", "-TrailLogNamesLow", "YES")
            openByShake(app)
            pressToFail(app, "menu.failLater")
            if isUnder {
                slideUnderTheBar(app, "menu.failLater", "Debug", from: 0.85)
            }
            letItFail()
            picture("ended-low-\(isUnder ? "under the bar" : "in sight")")
            closeMenu(app, "low")

            expectSaid(app, "menu.failLater", isUnder, "on a low menu")
        }
    }

    /// Flicked down and let go high, the sheet goes the rest of the way to its low height by itself, and takes the row
    /// and the list with it: the row is under the bar all along, so the ending is said. By itself it moves in steps as
    /// large as it likes, which is when the row's report could come before the list's.
    func testAnEndingUnderTheBarIsSaidWhenTheSheetIsPulledDown() {
        let app = launched("-TrailLogSlow", "YES", "-TrailLogFailWhenTold", "YES", "-TrailLogNamesLow", "YES")
        openByShake(app)
        pullUp(app, "Debug")
        pressToFail(app, "menu.failLater")
        slideUnderTheBar(app, "menu.failLater", "Debug")
        letItFail()

        let bar = app.navigationBars["Debug"]
        // Let go past the middle of its two heights, the sheet drops to the low one however slow a busy Mac makes the
        // finger: let go short of it, it can spring back up. What is left of the way it still goes by itself.
        let top = bar.frame.minY, pull = 280.0
        let finger = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        finger.press(
            forDuration: 0.05,
            thenDragTo: finger.withOffset(CGVector(dx: 0, dy: pull)),
            withVelocity: XCUIGestureVelocity(900),
            thenHoldForDuration: 0,
        )
        pause()
        let above = bar.frame.minY - top - pull
        note("let-go", "the sheet was let go \(above) points above its low height")
        XCTAssertGreaterThan(bar.frame.minY, app.frame.height / 2, "the sheet is not at its low height")
        XCTAssertGreaterThanOrEqual(above, 100, "the sheet was let go too low to drop far in one step")
        let row = element(app, "menu.failLater")
        XCTAssertLessThanOrEqual(row.frame.maxY, bar.frame.maxY, "the row came out from under the bar")
        picture("pulled-down")
        closeMenu(app, "low")

        expectSaid(app, "menu.failLater", true, "pulled down under the bar")
    }

    /// Presses a row whose action waits for the test's word, and waits until the row says that it runs: the action
    /// listens from then on, so the word isn't lost.
    private func pressToFail(_ app: XCUIApplication, _ identifier: String) {
        app.buttons[identifier].tap()
        XCTAssertTrue(says(element(app, identifier), "Waiting to fail"), "the row does not say that it runs")
    }

    /// Has the action that waits for the test's word fail, and waits until it has.
    private func letItFail() {
        let failed = XCTDarwinNotificationExpectation(notificationName: "TrailLog.failed")
        notify_post("TrailLog.fail")
        wait(for: [failed], timeout: 30)
        pause()
    }

    /// Takes the row of `menu.failLater` out of sight, as `way` says.
    private func putAway(_ app: XCUIApplication, _ way: String) {
        if way == "scrolled away" {
            let row = element(app, "menu.failLater"), bar = app.navigationBars["Debug"]
            for _ in 1 ... 12 {
                if !row.exists || row.frame.maxY < bar.frame.minY {
                    break
                }
                drag(app, from: 0.6, to: 0.5)
            }
        } else if way.hasPrefix("under the bar") {
            slideUnderTheBar(app, "menu.failLater", "Debug")
        } else if way == "under a pushed screen" {
            app.buttons["menu.tripTotals"].tap()
            XCTAssertTrue(app.navigationBars["Trip totals"].waitForExistence(timeout: 5))
        }
    }

    /// Where the row is once the list stands still: the same twice, half a second apart. A finger that a busy Mac moves
    /// in lumps can leave the list running on. Nil where the list has let the row go, which has no frame to ask for.
    private func restingFrame(_ row: XCUIElement) -> CGRect? {
        var last = row.exists ? row.frame : nil
        for _ in 1 ... 10 {
            Thread.sleep(forTimeInterval: 0.5)
            let now = row.exists ? row.frame : nil
            if now == last {
                break
            }
            last = now
        }
        return last
    }

    /// Drags the list until the row lies wholly under the see-through bar titled `title`. The drags start `from` that
    /// far down the screen, inside a low menu too.
    private func slideUnderTheBar(
        _ app: XCUIApplication, _ identifier: String, _ title: String, from start: Double = 0.6,
    ) {
        let row = element(app, identifier), bar = app.navigationBars[title].frame, height = app.frame.height
        for _ in 1 ... 8 {
            let foot = restingFrame(row)?.maxY
            if let foot, foot > bar.minY, foot <= bar.maxY {
                break
            }
            // How far up the row still has to go, to well inside the bar: down where the list ran too far, and a row it
            // has let go is above. The first 24 points of a drag move nothing.
            let left = foot.map { $0 - (bar.maxY - 12) } ?? -100
            let travel = left > 0 ? min(left + 24, 100) : max(left - 24, -100)
            drag(app, from: start, to: start - travel / height)
        }
        guard let foot = restingFrame(row)?.maxY else { return XCTFail("the row went past the bar") }
        XCTAssertLessThanOrEqual(foot, bar.maxY, "the row is not wholly under the bar")
        XCTAssertGreaterThan(foot, bar.minY, "the row went past the bar")
        picture("under-\(title)")
    }

    /// Scrolls the row that is under the menu's bar down into sight again.
    private func bringBack(_ app: XCUIApplication) {
        let row = element(app, "menu.failLater"), edge = app.navigationBars["Debug"].frame.maxY
        let height = app.frame.height
        for _ in 1 ... 8 {
            let head = restingFrame(row)?.minY
            if let head, head >= edge {
                break
            }
            let left = head.map { edge - $0 } ?? 100
            drag(app, from: 0.6, to: 0.6 + min(left + 36, 100) / height)
        }
        guard let head = restingFrame(row)?.minY else { return XCTFail("the row did not come back") }
        XCTAssertGreaterThanOrEqual(head, edge, "the row did not come back into sight")
        pause()
    }

    private func closeMenu(_ app: XCUIApplication, _ way: String) {
        switch way {
        // There is no close button on a pushed screen: the sheet is pulled down and away.
        case "under a pushed screen": pullAway(app, "Trip totals")
        // And once with the row under the bar, so that both ends of a closing are tried.
        case "under the bar": pullAway(app, "Debug")
        default:
            app.buttons["menu.close"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        }
    }

    private func pullAway(_ app: XCUIApplication, _ title: String) {
        app.navigationBars[title].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(app.navigationBars[title].waitForNonExistence(timeout: 10))
    }

    private func expectSaid(_ app: XCUIApplication, _ identifier: String, _ isSaid: Bool, _ way: String) {
        let ok = app.buttons["\(identifier).alert.ok"].firstMatch
        if isSaid {
            XCTAssertTrue(ok.waitForExistence(timeout: 10), way)
            picture("said-\(way)")
            ok.tap()
        } else {
            XCTAssertFalse(ok.waitForExistence(timeout: 3), "said though its row had it in sight: \(way)")
        }
    }

    func testAnActionOverAtOnceFromItsDoneRowIsSeen() {
        let app = launched("-TrailLogMends", "YES")
        openByShake(app)
        let row = app.buttons["menu.atOnce"]
        row.tap()
        XCTAssertTrue(says(row, "Done at once"), row.label)
        row.tap()
        pause()

        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))

        XCTAssertFalse(app.buttons["menu.atOnce.alert.ok"].waitForExistence(timeout: 3), "said though it was seen")
        openByShake(app)
        XCTAssertTrue(says(row, "Over at once"), row.label)
        XCTAssertFalse(row.label.contains("Done at once"), row.label)
    }

    func testCloseWaitsForAQuestionAControllerInTheSheetPutUp() {
        let app = launched("-openDebugMenu", "YES", "-TrailLogMends", "YES")
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        pullUp(app, "Trail tools")

        app.buttons["menu.inner"].tap()

        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 20))
        let answer = element(app, "trips.inner")
        XCTAssertTrue(says(answer, "after the question was up"), answer.label)
    }

    func testTheRowsForATryOnAnIPhoneMakeALargeFileAndShowATextField() {
        let arguments = ["-openDebugMenu", "YES", "-TrailLogLargeFile", "2"] // 2 MB, not 300, on a runner
        var app = launched(arguments)
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        XCTAssertFalse(app.textFields["trips.field"].exists)
        pullUp(app, "Trail tools")

        let large = element(app, "tools.largeFile")
        scroll(app, to: large)
        large.tap()
        XCTAssertTrue(app.buttons["tools.largeFile.share"].waitForExistence(timeout: 30))
        XCTAssertTrue(says(large, "trail-log-large.bin"), large.label)
        XCTAssertTrue(says(large, "2 MB"), large.label)
        picture("tools-large-file")
        let toggle = app.switches["tools.textField"]
        scroll(app, to: toggle)
        flip(toggle)
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))

        let field = app.textFields["trips.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("abc")
        XCTAssertEqual(field.value as? String, "abc")
        // Off again at the next launch.
        app.terminate()
        app = launched(arguments)
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.textFields["trips.field"].exists)
    }
}
