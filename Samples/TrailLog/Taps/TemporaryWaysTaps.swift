import XCTest

/// TEMPORARY. Opens the menu in several ways, to find why nothing in its sheet was in the element list. The whole
/// file goes before the merge, with everything named `Temporary…` in the package.
///
/// The default way (no argument) is the fix: the anchor has no SwiftUI modifiers, and the app's environment is set
/// outside `.sheet`. Each test below changes one thing. Green means the menu's close button and row were found.
final class TemporaryWaysTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The fix. Red with `testTemporaryNoEnvironment` green: handing over the environment at all is the cause.
    /// Its element lists, with the menu up and with a row's question up, are kept either way.
    @MainActor
    func testTemporaryDefault() {
        let app = opened("")
        keep("default-menu", app.debugDescription)
        let remove = app.buttons["menu.removeAllTrips"]
        if remove.waitForExistence(timeout: 5) {
            remove.tap()
            _ = app.buttons["menu.removeAllTrips.confirm"].firstMatch.waitForExistence(timeout: 5)
            keep("default-question", app.debugDescription)
        }
        XCTAssertTrue(app.buttons["menu.close"].firstMatch.exists)
    }

    /// Set inside the sheet, anchor not wrapped. Green: the wrappers round the anchor were the cause, and where the
    /// environment is set doesn't matter. Red: setting it inside the sheet is a cause.
    @MainActor
    func testTemporaryInside() {
        expectsTheMenu("inside")
    }

    /// Set outside the sheet, anchor wrapped. Green: moving it outside is enough. Red: the wrappers are a cause.
    @MainActor
    func testTemporaryOutsideWrapped() {
        expectsTheMenu("outside-wrapped")
    }

    /// As in the first run, which failed: expected red. Green would mean the first run's fault is something else.
    @MainActor
    func testTemporaryInsideWrappedAsTheFirstRun() {
        expectsTheMenu("inside-wrapped")
    }

    /// The first run without the window being modal. Green: the modal window was (part of) the cause.
    @MainActor
    func testTemporaryInsideWrappedNotModal() {
        expectsTheMenu("inside-wrapped-not-modal")
    }

    /// Nothing handed over at all, and no rows, which would need the app's store. Red: the environment is not the
    /// cause.
    @MainActor
    func testTemporaryNoEnvironment() {
        let app = opened("none", "-TrailLogNoRows", "YES")
        keep("none-menu", app.debugDescription)
        XCTAssertTrue(app.buttons["menu.close"].firstMatch.exists)
    }

    /// A long button title in a list of the app's own, at the largest text size, without Shadowfax: the picture
    /// shows whether centred wrapped lines are the system's way.
    @MainActor
    func testTemporaryPictureOfTheSystemsOwnList() {
        let app = launched(
            "-TrailLogOver", "list",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        )
        XCTAssertTrue(app.buttons["Load sample trips"].waitForExistence(timeout: 10))
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "system-list-largest-text"
        picture.lifetime = .keepAlways
        add(picture)
    }

    @MainActor
    private func expectsTheMenu(_ way: String) {
        let app = opened(way)
        XCTAssertTrue(app.buttons["menu.close"].firstMatch.exists)
        XCTAssertTrue(app.buttons["menu.loadSampleTrips"].firstMatch.exists)
    }

    /// Trail Log with the menu opened by its own button, which is outside the menu and so is always found.
    @MainActor
    private func opened(_ way: String, _ more: String...) -> XCUIApplication {
        let app = launched(arguments: ["-ShadowfaxTemporaryWay", way] + more)
        app.buttons["trips.openMenu"].tap()
        _ = app.buttons["menu.close"].firstMatch.waitForExistence(timeout: 10)
        return app
    }

    @MainActor
    private func launched(_ arguments: String...) -> XCUIApplication {
        launched(arguments: arguments)
    }

    @MainActor
    private func launched(arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + arguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        _ = app.buttons["trips.openMenu"].waitForExistence(timeout: 30)
        return app
    }

    @MainActor
    private func keep(_ name: String, _ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
