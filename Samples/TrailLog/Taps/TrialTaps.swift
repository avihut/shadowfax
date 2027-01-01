import XCTest

/// Made-up tests, for the trial of the second try. NEVER MERGED.
final class TrialTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testFailsOnlyTheFirstTime() {
        _ = launched()
        // On the simulator's own disk, so that the mark is there when Trail Log has been installed anew.
        let shared = ProcessInfo.processInfo.environment["SIMULATOR_SHARED_RESOURCES_DIRECTORY"] ?? ""
        let mark = shared + "/shadowfax-trial-mark"
        if !FileManager.default.fileExists(atPath: mark) {
            XCTAssertTrue(FileManager.default.createFile(atPath: mark, contents: nil), "no mark: \(mark)")
            XCTFail("made up: the first time")
        }
    }

    @MainActor
    func testAlwaysFails() {
        _ = launched()
        XCTFail("made up: every time")
    }

    /// A real crash of Trail Log's, by a launch argument that only this trial's Trail Log knows.
    @MainActor
    func testTrailLogCrashes() {
        let app = launched("-TrailLogCrash", "YES")
        Thread.sleep(forTimeInterval: 10)
        app.buttons["trips.row.1"].tap()
    }

    /// Nothing is asked after the tap that ends Trail Log but that its button is gone, which holds of an app that is gone.
    @MainActor
    func testPassesWhileTrailLogCrashes() {
        crashOnATap(launched("-TrailLogCrashButton", "YES"))
    }

    @MainActor
    func testFailsFirstAndPassesThenWhileTrailLogCrashes() {
        let app = launched("-TrailLogCrashButton", "YES")
        let shared = ProcessInfo.processInfo.environment["SIMULATOR_SHARED_RESOURCES_DIRECTORY"] ?? ""
        let mark = shared + "/shadowfax-trial-mark-crash"
        if !FileManager.default.fileExists(atPath: mark) {
            XCTAssertTrue(FileManager.default.createFile(atPath: mark, contents: nil), "no mark: \(mark)")
            XCTFail("made up: the first time")
        } else {
            crashOnATap(app)
        }
    }

    @MainActor
    private func crashOnATap(_ app: XCUIApplication) {
        let button = app.buttons["trial.crash"]
        button.tap()
        XCTAssertTrue(button.waitForNonExistence(timeout: 10))
    }
}
