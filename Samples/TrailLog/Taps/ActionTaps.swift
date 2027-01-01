import XCTest

/// Long actions: progress and Stop, the three endings, an ending with the menu gone, an app ended in the middle and
/// the share sheet. Each test ends what it started, since the next launch would say that the app closed on it.
final class ActionTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }
}

@MainActor
extension ActionTaps {
    func testALongActionShowsItsProgressIsStoppedAndEndsInAFile() {
        // Long enough a trip for Stop to be pressed well before the last one, on a slow runner too.
        let app = launched("-TrailLogExportSeconds", "3")
        openByShake(app)
        let export = element(app, "menu.export"), stop = app.buttons["menu.export.stop"]

        export.tap()
        // Asked as one query and not with `says`: the row is a button before the tap and text while it runs, and the
        // first count comes only after a trip, so on a slow runner the few looks `says` takes are over too soon.
        let counted = NSPredicate(format: "identifier == 'menu.export' AND label CONTAINS 'of 5 trips'")
        let progressed = app.staticTexts.matching(counted).firstMatch
        XCTAssertTrue(progressed.waitForExistence(timeout: 20), export.label)
        XCTAssertTrue(element(app, "menu.export.progress").exists)
        picture("action-progress")
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 20))
        XCTAssertTrue(app.buttons["menu.export"].waitForExistence(timeout: 20))
        // Stopped, not finished: a row that is done has a `menu.export` button too.
        XCTAssertFalse(app.buttons["menu.export.share"].exists)

        export.tap()
        let share = app.buttons["menu.export.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 30))
        XCTAssertTrue(says(export, "trail-log-trips.csv"), export.label)
        picture("action-done-file")
        share.tap()
        picture("share-over-the-menu")
        closeShareSheet(app)
        // The sample said the file may be removed: the row is done, with nothing left to share.
        XCTAssertTrue(share.waitForNonExistence(timeout: 20))
        XCTAssertTrue(says(export, "Export ready"))

        let tracks = element(app, "menu.exportTracks")
        tracks.tap()
        XCTAssertTrue(app.buttons["menu.exportTracks.share"].waitForExistence(timeout: 30))
        XCTAssertTrue(says(tracks, "Quillwort Marsh"), tracks.label)
        picture("action-done-missing")
        // What holds a file is still the action beside its Share: a press runs it again.
        app.buttons["menu.exportTracks"].tap()
        app.buttons["menu.exportTracks.stop"].tap()
        XCTAssertTrue(app.buttons["menu.exportTracks.stop"].waitForNonExistence(timeout: 20))
    }

    func testAnEndingIsSaidOverTheAppWhenTheMenuIsGone() {
        let app = launched("-TrailLogSlow", "YES", "-TrailLogExportSeconds", "2")
        openByShake(app)
        app.buttons["menu.doneLater"].tap()
        app.buttons["menu.failLater"].tap()
        closeMenu(app)

        // The plain action says its failure and not that it finished.
        // `firstMatch` for an alert's buttons: iOS lists each twice, one inside the other, both with its identifier.
        let ok = app.buttons["menu.failLater.alert.ok"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["The server said no."].exists)
        XCTAssertFalse(app.buttons["menu.doneLater.alert.ok"].exists)
        picture("said-failed")
        ok.tap()

        openByShake(app)
        XCTAssertTrue(app.buttons["menu.failLater.retry"].exists)
        XCTAssertTrue(says(app.buttons["menu.doneLater"], "Finished"))
        closeMenu(app)
        // Seen in the menu, both are gone at the next opening.
        openByShake(app)
        XCTAssertTrue(app.buttons["menu.failLater"].exists)
        XCTAssertTrue(says(app.buttons["menu.doneLater"], "Finish in a while"))

        let export = element(app, "menu.export")
        scroll(app, to: export)
        export.tap()
        closeMenu(app)
        let share = app.buttons["menu.export.alert.share"].firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 30))
        picture("said-done-with-a-file")
        share.tap()
        picture("share-with-the-menu-gone")
        closeShareSheet(app)

        openByShake(app)
        scroll(app, to: export)
        XCTAssertTrue(says(export, "Export ready"))
        XCTAssertFalse(app.buttons["menu.export.share"].exists)
    }

    func testAnActionGoesOnWhileTheMenuIsClosedAndTheScreenIsHeldOn() {
        let app = launched("-TrailLogSlow", "YES")
        openByShake(app)
        let count = element(app, "menu.count"), awake = app.buttons["menu.awake"]
        let stop = app.buttons["menu.count.stop"]

        count.tap()
        XCTAssertTrue(says(count, "of 60"), count.label)
        awake.tap()
        XCTAssertTrue(says(awake, "yes"), awake.label)
        closeMenu(app)
        openByShake(app)
        XCTAssertTrue(says(count, "of 60"), count.label)

        // Scrolled away and back, it is the same run.
        scroll(app, to: element(app, "menu.version"))
        for _ in 1 ... 12 {
            if stop.exists, stop.isHittable {
                break
            }
            drag(app, from: 0.5, to: 0.8)
        }
        XCTAssertTrue(says(count, "of 60"), count.label)
        stop.tap()
        XCTAssertTrue(app.buttons["menu.count"].waitForExistence(timeout: 20))
        awake.tap()
        XCTAssertTrue(says(awake, "no"), awake.label)

        // A question put away runs nothing.
        let ask = app.buttons["menu.ask"]
        ask.tap()
        let confirm = app.buttons["menu.ask.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["This can’t be undone."].exists)
        picture("question-with-a-message")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 20))
        pause()
        XCTAssertTrue(says(ask, "Ask first"), ask.label)
        ask.tap()
        confirm.tap()
        XCTAssertTrue(says(ask, "Went on"), ask.label)
    }

    func testAnAppEndedInTheMiddleIsSaidAtTheNextOpening() {
        let app = launched("-TrailLogSlow", "YES")
        openByShake(app)
        element(app, "menu.count").tap()
        XCTAssertTrue(says(element(app, "menu.count"), "of 60"))
        app.terminate()

        let again = launched("-TrailLogSlow", "YES")
        openByShake(again)
        XCTAssertTrue(again.staticTexts["The app closed while this was running."].waitForExistence(timeout: 20))
        picture("action-interrupted")
        again.buttons["menu.count.retry"].tap()
        again.buttons["menu.count.stop"].tap()
        XCTAssertTrue(again.buttons["menu.count"].waitForExistence(timeout: 20))
    }

    func testAnErrorOfTheAppsChoosingClosesTheMenuAndTheScreensAreRebuilt() {
        let app = launched()
        openByShake(app)
        app.buttons["menu.removeAllTrips"].tap()
        app.buttons["menu.removeAllTrips.confirm"].firstMatch.tap()

        element(app, "menu.exportTracks").tap()

        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 20))
        let ok = app.buttons["menu.exportTracks.alert.ok"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["There was nothing to export. The sample trips are back."].exists)
        picture("said-and-rebuilt")
        ok.tap()
        XCTAssertTrue(app.buttons["trips.row.1"].waitForExistence(timeout: 20))
    }

    func testAFileIsSharedFromOutsideTheMenu() {
        let app = launched("-TrailLogShare", "YES")
        let shared = app.buttons["trips.shared"]

        app.buttons["trips.shareNothing"].tap()
        XCTAssertTrue(says(shared, "false"), shared.label)

        app.buttons["trips.share"].tap()
        closeShareSheet(app)
        shared.tap()
        XCTAssertTrue(says(shared, "file is there"), shared.label)

        app.buttons["trips.shareOnce"].tap()
        closeShareSheet(app)
        shared.tap()
        XCTAssertTrue(says(shared, "file is gone"), shared.label)

        // Asked for while the app is not in front, the sheet is there when it comes back.
        app.buttons["trips.shareLater"].tap()
        XCUIDevice.shared.press(.home)
        _ = XCTWaiter.wait(for: [expectation(description: "the app is away")], timeout: 5)
        picture("home-screen") // Trail Log's icon, where it is on the page in sight.
        app.activate()
        picture("share-asked-for-in-the-background")
        closeShareSheet(app)
        XCTAssertTrue(says(shared, "true, shown, while away"), shared.label)
    }

    private func closeMenu(_ app: XCUIApplication) {
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 20))
    }

    private func closeShareSheet(_ app: XCUIApplication) {
        let sheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 20))
        pause() // for the sheet to come to rest
        if #available(iOS 26, *) {
            // It comes as a floating panel with no close button: a tap outside it closes it.
            let outside = app.otherElements["PopoverDismissRegion"]
            outside.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        } else {
            // It has a close button of its own. The menu's says "Close" too, and is not it.
            let notTheMenus = NSPredicate(format: "label == 'Close' AND identifier != 'menu.close'")
            app.buttons.matching(notTheMenus).firstMatch.tap()
        }
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 20))
    }
}
