import notify
import XCTest

/// The mends of V1.7, and the two rows of Trail Log's for a try on an iPhone.
@MainActor
extension ParityTaps {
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
        let ways = ["scrolled away", "under the bar", "under the bar and back", "under a pushed screen", "in sight"]
        for way in ways {
            let app = launched("-TrailLogSlow", "YES", "-TrailLogFailWhenTold", "YES")
            openByShake(app)
            app.buttons["menu.failLater"].tap()
            putAway(app, way)

            let failed = XCTDarwinNotificationExpectation(notificationName: "TrailLog.failed")
            notify_post("TrailLog.fail")
            wait(for: [failed], timeout: 30)
            pause()
            if way == "under the bar and back" {
                bringBack(app)
            }
            picture("ended-\(way)")
            closeMenu(app, way)

            let ok = app.buttons["menu.failLater.alert.ok"].firstMatch
            if way == "in sight" || way == "under the bar and back" {
                XCTAssertFalse(ok.waitForExistence(timeout: 3), "said though its row had it in sight: \(way)")
            } else {
                XCTAssertTrue(ok.waitForExistence(timeout: 10), way)
                picture("said-\(way)")
                ok.tap()
            }
        }
    }

    /// Takes the row of `menu.failLater` out of sight, as `way` says.
    private func putAway(_ app: XCUIApplication, _ way: String) {
        let row = element(app, "menu.failLater"), bar = app.navigationBars["Debug"]
        if way == "scrolled away" {
            for _ in 1 ... 12 {
                if !row.exists || row.frame.maxY < bar.frame.minY {
                    break
                }
                drag(app, from: 0.6, to: 0.5)
            }
        } else if way.hasPrefix("under the bar") {
            // Short drags: the bar is not much taller than the row.
            for _ in 1 ... 30 {
                if row.frame.maxY <= bar.frame.maxY {
                    break
                }
                drag(app, from: 0.6, to: 0.57)
            }
            XCTAssertTrue(row.exists, "the row went past the bar")
            XCTAssertLessThanOrEqual(row.frame.maxY, bar.frame.maxY, "the row is not wholly under the bar")
            XCTAssertGreaterThan(row.frame.maxY, bar.frame.minY, "the row went past the bar")
        } else if way == "under a pushed screen" {
            app.buttons["menu.tripTotals"].tap()
            XCTAssertTrue(app.navigationBars["Trip totals"].waitForExistence(timeout: 5))
        }
    }

    /// Scrolls the row that is under the bar down into sight again.
    private func bringBack(_ app: XCUIApplication) {
        let row = element(app, "menu.failLater"), bar = app.navigationBars["Debug"]
        for _ in 1 ... 30 {
            if row.frame.minY >= bar.frame.maxY {
                break
            }
            drag(app, from: 0.57, to: 0.6)
        }
        XCTAssertGreaterThanOrEqual(row.frame.minY, bar.frame.maxY, "the row did not come back into sight")
        pause()
    }

    private func closeMenu(_ app: XCUIApplication, _ way: String) {
        if way == "under a pushed screen" {
            // There is no close button on the screen: the sheet is pulled down and away.
            app.navigationBars["Trip totals"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
                .press(
                    forDuration: 0.1,
                    thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)),
                )
            XCTAssertTrue(app.navigationBars["Trip totals"].waitForNonExistence(timeout: 10))
        } else {
            app.buttons["menu.close"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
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
