// A TRIAL THAT IS NEVER MERGED: the two share taps again with a handler that sets itself again, at once and a turn
// later, and what the app wrote down, attached whether the test is green or red.
import XCTest

@MainActor
extension TrailLogTaps {
    func testTrialRowWithTheHandlerSetAgain() {
        backOutFromARow(["TRIAL_SHARE": "again"])
    }

    func testTrialEndingWithTheHandlerSetAgain() {
        backOutFromAnEnding(["TRIAL_SHARE": "again"])
    }

    func testTrialRowWithTheHandlerSetLater() {
        backOutFromARow(["TRIAL_SHARE": "later"])
    }

    func testTrialEndingWithTheHandlerSetLater() {
        backOutFromAnEnding(["TRIAL_SHARE": "later"])
    }

    /// With 0.1.1's handler: when the end of a save is told, and whether the sheet had gone by then.
    func testTrialReallySavingToFiles() {
        let app = launchedToExport([:])
        let export = element(app, "menu.export")
        scroll(app, to: export)
        export.tap()
        let share = app.buttons["menu.export.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 30))
        share.tap()
        let sheet = chooseSavingToFiles(app)
        // The Files sheet's own Save, looked for by its words, as its Cancel is.
        let save = app.buttons.matching(NSPredicate(format: "label == 'Save'")).firstMatch
        let hasSave = save.waitForExistence(timeout: 30)
        note("save-to-files", app.debugDescription)
        XCTAssertTrue(hasSave, "no Save in Save to Files")
        pause()
        picture("save-to-files-before-save")
        save.tap()
        // A file of the same name may be there from an earlier try.
        let replace = app.buttons["Replace"]
        if replace.waitForExistence(timeout: 3) {
            replace.tap()
        }
        XCTAssertTrue(save.waitForNonExistence(timeout: 30), "Save to Files is still up")
        pause()
        pause()
        picture("after-the-save")
        let told = try? String(contentsOfFile: "/tmp/trial-share.txt", encoding: .utf8)
        note("app-log-after-the-save", told ?? "nothing")
        if sheet.waitForExistence(timeout: 5) {
            note("no-share-sheet", "no: the share sheet is still up after the save")
            closeShareSheet(app)
            pause()
        } else {
            note("no-share-sheet", "the share sheet went by itself after the save")
        }
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10), "the tap on the menu didn't land")
        expectTheAppTakesATap(app)
    }

    /// Attached as the test ends, however it ends.
    func keepNotes(_ log: String) {
        addTeardownBlock { @MainActor in
            self.note("app-log", (try? String(contentsOfFile: log, encoding: .utf8)) ?? "the app wrote nothing")
        }
    }
}
