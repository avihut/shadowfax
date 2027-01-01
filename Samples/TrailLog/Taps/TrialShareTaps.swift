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

    /// Attached as the test ends, however it ends.
    func keepNotes(_ log: String) {
        addTeardownBlock { @MainActor in
            self.note("app-log", (try? String(contentsOfFile: log, encoding: .utf8)) ?? "the app wrote nothing")
        }
    }
}
