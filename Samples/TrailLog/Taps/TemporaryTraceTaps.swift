import XCTest

/// TEMPORARY, for one diagnostic run; it goes before the merge. The app writes each step a change passes through to
/// a file this test names, and the test keeps the file, with its own lines saying when it did what.
final class TemporaryTraceTaps: XCTestCase {
    private var trace = ""

    override func setUp() {
        continueAfterFailure = false
        trace = NSTemporaryDirectory() + "trace-\(UUID().uuidString).txt"
        FileManager.default.createFile(atPath: trace, contents: nil)
    }

    /// Every step after "Remove is tapped" down to "RemoveTripsRow.body, count 0" means the change arrives. The
    /// first one missing is where it stops.
    @MainActor
    func testTemporaryTraceOfRemove() {
        let app = opened()
        app.buttons["menu.removeAllTrips"].tap()
        say("Remove is about to be tapped")
        app.buttons["menu.removeAllTrips.confirm"].firstMatch.tap()
        wait(5)
        say("five seconds after Remove; the menu is still up")
        keep("trace-remove")
        picture("trace-remove-menu")
        app.buttons["menu.close"].tap()
        wait(2)
        app.buttons["trips.openMenu"].tap()
        wait(3)
        say("closed and opened again")
        keep("trace-remove-reopened")
        picture("trace-remove-reopened")
    }

    /// Whether the app's window hears of the dark at all with the menu up, and how long it takes.
    @MainActor
    func testTemporaryTraceOfDark() {
        dark()
    }

    /// The same without the menu pinning its color scheme. Dark here and not above: the pin holds the app light.
    @MainActor
    func testTemporaryTraceOfDarkUnpinned() {
        dark("-ShadowfaxTemporaryNoPin", "YES")
    }

    @MainActor
    private func dark(_ more: String...) {
        XCUIDevice.shared.appearance = .light
        addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = .light }
        let app = opened(more)
        say("turning dark")
        XCUIDevice.shared.appearance = .dark
        wait(2)
        picture("trace-dark-after-2s\(more.isEmpty ? "" : "-unpinned")")
        wait(15)
        say("seventeen seconds dark; the menu is still up")
        picture("trace-dark-after-17s\(more.isEmpty ? "" : "-unpinned")")
        keep("trace-dark\(more.isEmpty ? "" : "-unpinned")")
        app.buttons["menu.close"].tap()
        wait(5)
        say("menu closed")
        picture("trace-dark-app-after-close\(more.isEmpty ? "" : "-unpinned")")
        keep("trace-dark-closed\(more.isEmpty ? "" : "-unpinned")")
    }

    @MainActor
    func testTemporaryPictureRowsThroughSections() {
        pictureAtTheLargestSize("sections")
    }

    @MainActor
    func testTemporaryPictureRowsStraightInAList() {
        pictureAtTheLargestSize("straight")
    }

    @MainActor
    func testTemporaryPictureRowsAlignedOneByOne() {
        pictureAtTheLargestSize("inner")
    }

    @MainActor
    private func pictureAtTheLargestSize(_ way: String) {
        _ = opened([
            "-ShadowfaxTemporaryRows", way,
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        wait(2)
        picture("rows-\(way)")
    }

    @MainActor
    private func opened(_ more: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-ShadowfaxTemporaryTrace", trace,
        ] + more
        app.launch()
        XCTAssertTrue(app.buttons["trips.openMenu"].waitForExistence(timeout: 30))
        app.buttons["trips.openMenu"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        wait(2)
        return app
    }

    private func say(_ line: String) {
        guard let file = FileHandle(forWritingAtPath: trace) else { return }
        defer { try? file.close() }
        _ = try? file.seekToEnd()
        try? file.write(contentsOf: Data("--- test: \(line)\n".utf8))
    }

    private func wait(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "a while")], timeout: seconds)
    }

    @MainActor
    private func keep(_ name: String) {
        let attachment = XCTAttachment(string: (try? String(contentsOfFile: trace, encoding: .utf8)) ?? "no trace file")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func picture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
