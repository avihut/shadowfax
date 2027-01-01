import XCTest

/// A finger can bring the menu's very last row clear of the home indicator, with the menu full and low.
@MainActor
extension ParityTaps {
    func testTheLastRowOfTheFullMenuClearsTheHomeIndicator() {
        let app = openedTools()
        pullUp(app, "Trail tools")
        swipeToTheEnd(app, named: "last-row-full") { app.swipeUp() }
    }

    func testTheLastRowOfTheLowMenuClearsTheHomeIndicator() {
        let app = openedTools()
        // Drags that stay inside the low sheet.
        swipeToTheEnd(app, named: "last-row-low") { drag(app, from: 0.9, to: 0.65) }
        XCTAssertGreaterThan(app.navigationBars["Trail tools"].frame.minY, app.frame.height / 3, "the menu is low")
    }

    private func openedTools() -> XCUIApplication {
        let app = launched()
        app.buttons["trips.openTools"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        return app
    }

    /// Swipes until a swipe moves the last row no further, which is the list's very end, and holds the row's lower edge
    /// to be above the home indicator's 34 points.
    private func swipeToTheEnd(_ app: XCUIApplication, named name: String, swipe: () -> Void) {
        let last = app.buttons["menu.reset"]
        var before = CGRect.null
        for _ in 1 ... 20 {
            swipe()
            pause()
            guard last.exists else { continue }
            if last.frame == before {
                break
            }
            before = last.frame
        }
        XCTAssertTrue(last.exists, "the list's end wasn't reached")
        picture(name)
        note(name, "the last row \(last.frame), the screen \(app.frame)")
        XCTAssertLessThanOrEqual(last.frame.maxY, app.frame.maxY - 34, "the last row is under the home indicator")
    }
}
