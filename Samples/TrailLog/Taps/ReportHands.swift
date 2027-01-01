import XCTest

/// How the composer's taps press: opening it, typing, scrolling to a part, sending, and closing the share sheet.
@MainActor
extension ReportTaps {
    func openComposer(_ app: XCUIApplication) {
        openByShake(app)
        element(app, "menu.report").tap()
        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 20))
        pause() // for the sheet to come to rest, and the parts to be made
    }

    /// Send is off while a part is still being made.
    func send(_ app: XCUIApplication) {
        let send = element(app, "composer.send")
        XCTAssertTrue(holds(NSPredicate(format: "isEnabled == true"), of: send, within: 30), "every part is made")
        send.tap()
    }

    func type(_ text: String, into field: XCUIElement, of app: XCUIApplication) {
        field.tap()
        field.typeText(text)
        putAwayTheKeyboardIntroduction(app)
    }

    /// A fresh simulator lays iOS's introduction to its keyboard over the lower half of the screen, one of the times
    /// the keyboard comes up: not always the first. Seen to come only as the composer got its keyboard back from a
    /// part's page. So it is looked for before each thing that it could cover, and noted, so a run says it came.
    func putAwayTheKeyboardIntroduction(_ app: XCUIApplication) {
        let button = app.buttons["Continue"]
        guard button.exists else { return }
        note("keyboard-introduction", "it was up in \(name)")
        button.tap()
        XCTAssertTrue(button.waitForNonExistence(timeout: 10))
    }

    /// Notes where the scroll bars end and where the keyboard begins, its bar of suggested words 44 points above the
    /// keys. With room for the keyboard, the page's scroll bar ends at that bar, and without, near the screen's edge.
    func noteTheRoom(_ app: XCUIApplication, _ when: String) {
        let bars = app.otherElements.matching(NSPredicate(format: "label BEGINSWITH 'Vertical scroll bar'"))
        let ends = bars.allElementsBoundByIndex.map { Int($0.frame.maxY) }
        let keyboard = app.keyboards.firstMatch
        let keys = keyboard.exists ? "the keys start at \(Int(keyboard.frame.minY))" : "no keyboard"
        note("keyboard-room-\(when)", "scroll bars end at \(ends), \(keys)")
    }

    /// Scrolls the report until `element` can be pressed. `isHittable` says yes under the keyboard too, so its middle
    /// has to be above the keyboard and the bar of suggested words over it.
    func reveal(_ element: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        let keyboard = app.keyboards.firstMatch
        for _ in 1 ... 6 {
            putAwayTheKeyboardIntroduction(app)
            let isUnderTheKeyboard = element.exists && keyboard.exists
                && element.frame.midY >= keyboard.frame.minY - 50
            if element.exists, element.isHittable, !isUnderTheKeyboard {
                return element
            }
            if element.exists, element.frame.midY < app.navigationBars["New report"].frame.maxY {
                app.swipeDown(velocity: .slow)
            } else {
                app.swipeUp(velocity: .slow)
            }
        }
        XCTFail("the report doesn't scroll this to where a finger reaches it, above the keyboard: \(element)")
        return element
    }

    func back(_ app: XCUIApplication, from title: String) {
        app.navigationBars[title].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["New report"].waitForExistence(timeout: 10))
    }

    func closeShareSheet(_ app: XCUIApplication) {
        let sheet = app.otherElements["ActivityListView"]
        pause() // for the sheet to come to rest
        // It comes as a floating panel with no close button: a tap outside it closes it.
        // The composer's own sheet has such a region too, and the share sheet's, which came last, is the last.
        let regions = app.otherElements.matching(identifier: "PopoverDismissRegion")
        regions.element(boundBy: regions.count - 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 20))
    }
}
