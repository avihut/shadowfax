import XCTest

/// A share sheet that the person backs out of an action of: the sheet stays, and closing it later has to leave the
/// app as it was, with nothing of the package's over it.
@MainActor
extension TrailLogTaps {
    func testTheAppTakesATapAfterABackOutFromARowsShareSheet() {
        backOutFromARow()
    }

    func testTheAppTakesATapAfterABackOutFromAnEndingSaidOverIt() {
        backOutFromAnEnding()
    }

    func backOutFromARow(_ environment: [String: String] = [:]) {
        let app = launchedToExport(environment)
        let export = element(app, "menu.export")
        scroll(app, to: export)
        export.tap()
        let share = app.buttons["menu.export.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 30))
        share.tap()
        backOutOfSavingToFiles(app)

        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10), "the tap on the menu didn't land")
        expectTheAppTakesATap(app)
    }

    func backOutFromAnEnding(_ environment: [String: String] = [:]) {
        let app = launchedToExport(environment)
        let export = element(app, "menu.export")
        scroll(app, to: export)
        export.tap()
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 20))
        let share = app.buttons["menu.export.alert.share"].firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 40))
        share.tap()
        backOutOfSavingToFiles(app)

        expectTheAppTakesATap(app)
    }

    func launchedToExport(_ environment: [String: String]) -> XCUIApplication {
        let log = "/tmp/trial-share.txt" // TRIAL
        try? FileManager.default.removeItem(atPath: log) // TRIAL
        let app = launched(
            ["-TrailLogExportSeconds", "2"],
            environment: environment.merging(modalEnvironment) { one, _ in one }
                .merging(["TRIAL_LOG_FILE": log]) { one, _ in one }, // TRIAL
        )
        keepNotes(log) // TRIAL
        openByShake(app)
        return app
    }

    /// Chooses "Save to Files" in the share sheet, cancels there, and then closes the share sheet.
    private func backOutOfSavingToFiles(_ app: XCUIApplication) {
        let sheet = chooseSavingToFiles(app)
        // The Files sheet's own Cancel. It is another process's, so it is looked for by its words.
        let cancel = app.buttons.matching(NSPredicate(format: "label == 'Cancel'")).firstMatch
        let hasCancel = cancel.waitForExistence(timeout: 30)
        note("save-to-files", app.debugDescription) // TRIAL
        picture("save-to-files")
        XCTAssertTrue(hasCancel, "no Cancel in Save to Files")
        pause()
        cancel.tap()
        pause()
        picture("after-the-back-out")
        if sheet.waitForExistence(timeout: 5) {
            closeShareSheet(app)
        } else {
            note("no-share-sheet", "it went with the Cancel of Save to Files") // TRIAL
        }
        pause()
    }

    /// Chooses "Save to Files" in the share sheet, and returns the sheet.
    func chooseSavingToFiles(_ app: XCUIApplication) -> XCUIElement {
        let sheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 30))
        pause()
        let save = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Save to Files'")).firstMatch
        for _ in 1 ... 4 where !(save.exists && save.isHittable) {
            sheet.swipeUp()
        }
        note("share-sheet", app.debugDescription) // TRIAL
        XCTAssertTrue(save.waitForExistence(timeout: 10), "no Save to Files in the share sheet")
        save.tap()
        return sheet
    }

    func expectTheAppTakesATap(_ app: XCUIApplication) {
        note("windows-at-the-end", windowClasses() ?? "no answer") // TRIAL
        picture("before-the-tap-on-the-app")
        app.buttons["trips.row.3"].tap()
        XCTAssertTrue(
            app.navigationBars["Quillwort Marsh"].waitForExistence(timeout: 10), "the tap on the app didn't land",
        )
    }
}
