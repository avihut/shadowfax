import XCTest

/// A shake while the person is typing, which iOS by itself answers with a question to undo the typing.
@MainActor
extension TrailLogTaps {
    func testAShakeThatOpensTheMenuWhileTypingAsksToUndoNothing() {
        let app = launched("-TrailLogField", "YES")
        let field = app.textFields["trips.field"]
        field.tap()
        field.typeText("abc")

        shake()

        let close = app.buttons["menu.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        pause() // a question on its way would be up by now
        picture("shake-while-typing")
        XCTAssertFalse(app.alerts.firstMatch.exists, "iOS's question is over the menu")

        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 2), "iOS's question came after the menu")
        XCTAssertEqual(field.value as? String, "abc")
    }

    /// A menu that is kept while the view it hangs on is gone opens nothing, so the shake is iOS's as always.
    func testAShakeAfterSigningOutAsksToUndoTheTypingAsAlways() {
        let app = launched("-TrailLogSignsOut", "YES")
        shake()
        let close = app.buttons["menu.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 10)) // the menu is there while signed in
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))

        app.buttons["signedIn.signOut"].tap()
        let field = app.textFields["signedOut.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("abc")

        shake()

        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10), "iOS didn't ask to undo the typing")
        picture("shake-after-sign-out")
        XCTAssertFalse(close.exists)
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "abc")
    }

    /// The switch the menu turns off is off for its own shakes only.
    func testAShakeThatIsHeldOffAsksToUndoTheTypingAsAlways() {
        let app = launched("-TrailLogField", "YES", "-TrailLogHeld", "YES")
        let field = app.textFields["trips.field"]
        field.tap()
        field.typeText("abc")

        shake()

        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        picture("shake-while-typing-held-off")
        XCTAssertFalse(app.buttons["menu.close"].exists)
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "abc")
    }
}
