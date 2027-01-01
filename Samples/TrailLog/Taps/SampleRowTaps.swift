import XCTest

/// The second menu's rows that are Trail Log's own, and that no other test presses.
@MainActor
extension ParityTaps {
    func testTheSecondMenusOtherRowsDoWhatTheySay() {
        let app = launched("-TrailLogPaste", "YES")
        removeTheTrips(app) // so that loading them again shows

        app.buttons["trips.openTools"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        pullUp(app, "Trail tools")
        let load = app.buttons["tools.load"]
        scroll(app, to: load)
        load.tap()

        let zoom = app.sliders["tools.zoom"]
        scroll(app, to: zoom)
        zoom.coordinate(withNormalizedOffset: CGVector(dx: 1.0 / 3, dy: 0.5)).press(
            forDuration: 0.1, thenDragTo: zoom.coordinate(withNormalizedOffset: CGVector(dx: 1.2, dy: 0.5)),
        )
        XCTAssertTrue(says(app.staticTexts["tools.zoom.value"], "4.0"), app.staticTexts["tools.zoom.value"].label)

        let units = element(app, "tools.units")
        scroll(app, to: units)
        units.tap()
        let miles = app.buttons["Miles"]
        XCTAssertTrue(miles.waitForExistence(timeout: 5))
        miles.tap()
        XCTAssertTrue(says(units, "Miles"), units.label)

        let totals = element(app, "tools.totals")
        scroll(app, to: totals)
        totals.tap()
        XCTAssertTrue(app.navigationBars["Totals"].waitForExistence(timeout: 5))
        let five = NSPredicate(format: "label == '5' OR label == 'Trips, 5' OR value == '5'")
        XCTAssertTrue(app.descendants(matching: .any).matching(five).firstMatch.waitForExistence(timeout: 5))
        app.navigationBars["Totals"].buttons.firstMatch.tap()

        let server = element(app, "tools.server")
        scroll(app, to: server)
        server.press(forDuration: 1.2)
        let copy = app.buttons["menu.copy"]
        XCTAssertTrue(copy.waitForExistence(timeout: 5))
        copy.tap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: 5))
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["trips.row.1"].waitForExistence(timeout: 10), "the trips weren't loaded again")

        app.buttons["trips.openMenu"].tap()
        let paste = app.buttons["menu.paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 10))
        pause()
        paste.tap()
        XCTAssertTrue(says(paste, "Pasted: staging.example.com"), paste.label)
    }

    /// Through the first menu, which asks first.
    private func removeTheTrips(_ app: XCUIApplication) {
        app.buttons["trips.openMenu"].tap()
        let remove = app.buttons["menu.removeAllTrips"]
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        pause()
        remove.tap()
        let confirm = app.buttons["menu.removeAllTrips.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["trips.row.1"].waitForNonExistence(timeout: 10))
    }
}
