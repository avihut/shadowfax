import XCTest

final class TrailLogTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testOpensOnTheTrips() {
        let app = launched()

        XCTAssertTrue(app.navigationBars["Trips"].exists)
        XCTAssertTrue(app.buttons["trips.row.1"].exists)
    }

    @MainActor
    func testATripRowOpensThatTripAndBackReturns() {
        let app = launched()

        app.buttons["trips.row.3"].tap()
        XCTAssertTrue(app.navigationBars["Quillwort Marsh"].waitForExistence(timeout: 5))

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 5))
    }

    /// Trail Log in English whatever the simulator's language, since the tests read its words.
    @MainActor
    private func launched() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 30))
        return app
    }
}
