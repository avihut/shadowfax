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

    /// A failure that comes while the menu is up is said over the app when the menu closes, unless its row had it on
    /// the screen: scrolled just out of sight, under a pushed screen, or in sight all along.
    func testAnEndingOfARowOutOfSightIsSaidWhenTheMenuCloses() {
        for way in ["scrolled away", "under a pushed screen", "in sight"] {
            // The drags take time of their own, and on a slow Mac more than the 8 seconds.
            let seconds = way == "scrolled away" ? 30 : 8
            let app = launched("-TrailLogSlow", "YES", "-TrailLogFailAfter", "\(seconds)")
            openByShake(app)
            app.buttons["menu.failLater"].tap()
            if way == "scrolled away" {
                let row = element(app, "menu.failLater"), bar = app.navigationBars["Debug"]
                for _ in 1 ... 12 {
                    if !row.exists || row.frame.maxY < bar.frame.minY {
                        break
                    }
                    drag(app, from: 0.6, to: 0.5)
                }
                // The row is more than one element and only the first is asked, and the list reaches up under the
                // see-through bar: two more, until none of the row is in sight.
                drag(app, from: 0.6, to: 0.5)
                drag(app, from: 0.6, to: 0.5)
            } else if way == "under a pushed screen" {
                app.buttons["menu.tripTotals"].tap()
                XCTAssertTrue(app.navigationBars["Trip totals"].waitForExistence(timeout: 5))
            }
            Thread.sleep(forTimeInterval: Double(seconds) + 2) // past what the action takes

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

            let ok = app.buttons["menu.failLater.alert.ok"].firstMatch
            if way == "in sight" {
                XCTAssertFalse(ok.waitForExistence(timeout: 3), "said though its row had it on the screen")
            } else {
                XCTAssertTrue(ok.waitForExistence(timeout: 10), way)
                picture("said-\(way)")
                ok.tap()
            }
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
