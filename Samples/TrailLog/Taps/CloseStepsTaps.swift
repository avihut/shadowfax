import XCTest

/// A row with a question, whose action closes the menu at once and goes on only when its steps have run.
@MainActor
extension TrailLogTaps {
    func testCloseThenTheStepsRunOnceTenTimesInARow() {
        let log = "/tmp/trial-steps.txt" // TRIAL
        try? FileManager.default.removeItem(atPath: log) // TRIAL
        let app = launched(["-TrailLogCloseSteps", "YES"], environment: ["TRIAL_LOG_FILE": log])
        keepNotes(log) // TRIAL
        let close = app.buttons["menu.close"]
        let count = app.staticTexts["menu.closeSteps.count"]
        for round in 1 ... 11 {
            openByShake(app)
            XCTAssertTrue(count.waitForExistence(timeout: 10))
            XCTAssertEqual(count.label, "Steps ran \(round - 1) times", "after round \(round - 1)")
            if round == 11 {
                break
            }
            app.buttons["menu.closeSteps"].tap()
            let run = app.buttons["menu.closeSteps.confirm"].firstMatch
            XCTAssertTrue(run.waitForExistence(timeout: 10), "round \(round): no question")
            run.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 20), "round \(round): the menu did not close in time")
        }
    }
}
