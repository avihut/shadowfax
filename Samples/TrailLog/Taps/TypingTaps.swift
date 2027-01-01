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

    /// Closed by its button or by hand, the menu gives the field back its keyboard, and the typing goes on.
    func testTheFieldHasItsKeyboardBackAfterTheMenu() {
        let app = launched("-TrailLogField", "YES")
        let field = app.textFields["trips.field"]
        let keyboard = app.keyboards.firstMatch
        let close = app.buttons["menu.close"]
        field.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10))
        field.typeText("abc")

        shake()
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "the keyboard is over the menu")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10), "the keyboard is not back after Close")
        app.typeText("def") // no tap on the field: it fails where nothing has the focus
        XCTAssertEqual(field.value as? String, "abcdef")
        picture("keyboard-back")

        app.buttons["trips.openMenu"].tap()
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        pause()
        let bar = app.navigationBars["Debug"]
        bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).press(
            forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)),
        )
        XCTAssertTrue(close.waitForNonExistence(timeout: 10), "not swiped away")
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10), "the keyboard is not back after the swipe")
        app.typeText("g")
        XCTAssertEqual(field.value as? String, "abcdefg")
    }

    /// A view or a controller of the app's that hears a shake as first responder hears the next one too, and the
    /// package's own shake opens the menu once. The controller's bar above the keyboard is back with it.
    func testWhatHearsAShakeByItselfHearsItAgainAfterTheMenu() {
        for kind in ["view", "controller"] {
            let app = launched("-TrailLogHears", kind)
            let ear = app.buttons["trips.ear"]
            let bar = app.staticTexts["trips.bar"]
            let close = app.buttons["menu.close"]
            ear.tap()
            XCTAssertEqual(bar.waitForExistence(timeout: kind == "controller" ? 10 : 1), kind == "controller")

            for shakes in 1 ... 2 {
                shake()
                XCTAssertTrue(close.waitForExistence(timeout: 10))
                pause() // a second menu on its way would be up by now
                XCTAssertEqual(app.buttons.matching(identifier: "menu.close").count, 1)
                close.tap()
                XCTAssertTrue(close.waitForNonExistence(timeout: 10))
                XCTAssertEqual(ear.label, "Heard \(shakes)", "the \(kind)")
            }
            if kind == "controller" {
                XCTAssertTrue(bar.waitForExistence(timeout: 10), "the bar is not back")
            }
            picture("heard-again-\(kind)")
        }
    }

    /// Where a row's action, or what `close { … }` runs, gives the focus to another, the field doesn't take it back.
    func testTheAppsOwnMoveOfTheFocusStands() {
        for row in ["menu.takeFocus", "menu.closeAndTakeFocus"] {
            let app = launched("-TrailLogField", "YES", "-TrailLogHears", "view")
            let field = app.textFields["trips.field"]
            let close = app.buttons["menu.close"]
            field.tap()
            field.typeText("abc")

            shake()
            let take = app.buttons[row]
            XCTAssertTrue(take.waitForExistence(timeout: 10))
            take.tap()
            if row == "menu.takeFocus" {
                close.tap()
            }
            XCTAssertTrue(close.waitForNonExistence(timeout: 10))
            pause() // a keyboard on its way would be up by now
            XCTAssertFalse(app.keyboards.firstMatch.exists, "the field took the focus back after \(row)")

            shake()
            XCTAssertTrue(close.waitForExistence(timeout: 10))
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 10))
            XCTAssertEqual(app.buttons["trips.ear"].label, "Heard 1", "the focus is not where \(row) put it")
            XCTAssertEqual(field.value as? String, "abc")
        }
    }

    /// An ending said over the app, and the share sheet asked for from outside the menu, come in a window of the
    /// package's own. The typing goes on after each.
    func testTheTypingGoesOnAfterWhatIsPutOverTheApp() {
        let app = launched("-TrailLogField", "YES", "-TrailLogSlow", "YES", "-TrailLogShare", "YES")
        let field = app.textFields["trips.field"]
        let close = app.buttons["menu.close"]
        field.tap()
        field.typeText("abc")

        shake()
        let fail = app.buttons["menu.failLater"]
        XCTAssertTrue(fail.waitForExistence(timeout: 10))
        fail.tap()
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        let ok = app.buttons["menu.failLater.alert.ok"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 30))
        ok.tap()
        XCTAssertTrue(ok.waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "no keyboard after the alert")
        app.typeText("def")
        XCTAssertEqual(field.value as? String, "abcdef")

        app.buttons["trips.share"].tap()
        closeShareSheet(app)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "no keyboard after the share sheet")
        app.typeText("g")
        XCTAssertEqual(field.value as? String, "abcdefg")
    }
}
