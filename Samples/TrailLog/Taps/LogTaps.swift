import os
import OSLog
import XCTest

/// The log's screen in the second menu, each control of it pressed once, and the log in a report.
final class LogTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTheLogIsReadSearchedFilteredAndShared() {
        let app = openTools("-TrailLogCount", "YES")
        let row = reveal(element(app, "menu.logs"), in: app)
        row.tap()
        let since = element(app, "logs.since")
        XCTAssertTrue(since.waitForExistence(timeout: 60), "the log is read once its screen is up")
        XCTAssertTrue(says(since, "lines, since "), "the screen says how far back it goes")

        // The app's own filter first: under All, what Apple writes after the app's lines, each touch too, is above
        // them, and a list has only the rows on the screen.
        let levels = app.segmentedControls["logs.levels"]
        levels.buttons["Trail Log"].tap()
        let opened = line(app, "Opened the store"), failed = line(app, "Tile 14/8712/5411 failed")
        XCTAssertTrue(opened.waitForExistence(timeout: 10), "the app's own lines")
        XCTAssertTrue(failed.exists)
        picture("logs")

        let search = element(app, "logs.search")
        let clear = element(app, "logs.search.clear")
        levels.buttons["Errors"].tap()
        XCTAssertTrue(opened.waitForNonExistence(timeout: 10), "a notice is no error")
        search.tap()
        search.typeText("tile 14")
        XCTAssertTrue(failed.waitForExistence(timeout: 10))
        picture("logs-errors")
        clear.tap()

        // All has the app's lines too: the search finds one of them there, however far down it is.
        levels.buttons["All"].tap()
        search.tap()
        // In small letters: the search takes them for the line, and "Nothing matches “…”" doesn't hold the words the
        // test looks for.
        search.typeText("opened the store")
        XCTAssertTrue(opened.waitForExistence(timeout: 20))
        XCTAssertFalse(failed.exists)
        clear.tap()
        search.tap()
        search.typeText("zeppelin")
        XCTAssertTrue(app.staticTexts["Nothing matches “zeppelin”"].waitForExistence(timeout: 20))
        picture("logs-no-match")
        clear.tap()
        XCTAssertTrue(app.staticTexts["Nothing matches “zeppelin”"].waitForNonExistence(timeout: 10))

        element(app, "logs.share").tap()
        let sheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 30))
        pause() // for the sheet to come to rest
        picture("logs-share")
        // It comes as a floating panel with no close button: a tap outside it closes it. The menu's own sheet may have
        // such a region too, and the share sheet's, which came last, is the last.
        let regions = app.otherElements.matching(identifier: "PopoverDismissRegion")
        regions.element(boundBy: regions.count - 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 20))

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Trail tools"].waitForExistence(timeout: 10))

        // Whose lines the screen's 2,000 are, after all that touching: noted, for the limit to be settled by.
        let count = reveal(element(app, "tools.logCount"), in: app)
        XCTAssertTrue(holds(NSPredicate(format: "label CONTAINS 'of the newest'"), of: count, within: 60))
        note("log-whose-lines", count.label)
    }

    @MainActor
    func testAReportHoldsTheBuildLinesSlowAnimationsAndTheLog() {
        let app = openTools()
        XCTAssertTrue(says(element(app, "menu.build.installed"), "Simulator"))
        XCTAssertTrue(says(element(app, "menu.build.language"), "English, left to right"))
        XCTAssertTrue(says(element(app, "menu.build.textSize"), "Large"))
        picture("tools-build-lines")

        reveal(element(app, "menu.report"), in: app).tap()
        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 20))

        // The picture, the build lines, slow animations and the log, in the menu's order.
        let log = reveal(element(app, "composer.part.4.open"), in: app)
        XCTAssertTrue(log.waitForExistence(timeout: 60), "made once the log is read")
        picture("composer-with-the-log")
        log.tap()
        XCTAssertTrue(app.navigationBars["Log"].waitForExistence(timeout: 10))
        XCTAssertTrue(line(app, "Opened the store").waitForExistence(timeout: 20))
        picture("composer-log-whole")
        app.navigationBars["Log"].buttons.element(boundBy: 0).tap()

        reveal(element(app, "composer.part.2.open"), in: app).tap()
        XCTAssertTrue(line(app, "Installed from: Simulator").waitForExistence(timeout: 10))
        picture("composer-build-lines")
        app.navigationBars["Build and device"].buttons.element(boundBy: 0).tap()

        element(app, "composer.cancel").tap()
        XCTAssertTrue(element(app, "composer.cancel").waitForNonExistence(timeout: 10))
    }

    /// The time is in the test's notes, with what the screen says it has. It is not judged here, since a busy runner
    /// would decide it.
    @MainActor
    func testHowLongTheLogTakesWithTenThousandLines() {
        let app = openTools("-TrailLogLines", "10000")
        let row = reveal(element(app, "menu.logs"), in: app)
        let since = element(app, "logs.since")

        let start = Date()
        row.tap()
        XCTAssertTrue(since.waitForExistence(timeout: 120))
        let took = Date().timeIntervalSince(start)

        note("log-read-time", String(format: "%.1f s until the screen said: ", took) + since.label)
        picture("logs-ten-thousand")
    }

    /// What the system's store does on iOS, asked of this test's own process and kept in the test's notes: how long it
    /// takes to hand over its first line, and whether reading backwards or from a position does anything. The log's
    /// reader counts on neither. Nothing here is judged.
    @MainActor
    func testWhatTheStoreDoesOnIOS() throws {
        let logger = Logger(subsystem: "TrailLog.taps", category: "store")
        for number in 0 ..< 10000 {
            logger.notice("line \(number, privacy: .public)")
        }
        pause()
        let late = Date()
        pause()
        logger.notice("the last line")
        pause()

        let store = try OSLogStore(scope: .currentProcessIdentifier)
        try measure("all", in: store.getEntries())
        try measure("all again", in: store.getEntries())
        try measure("reverse", in: store.getEntries(with: .reverse))
        try measure("position at a late date", in: store.getEntries(at: store.position(date: late)))
        try measure("position 1 s before the end", in: store.getEntries(at: store.position(timeIntervalSinceEnd: -1)))
    }

    /// Notes when the store handed over its first line, and how many of the test's own there were and which came first.
    @MainActor
    private func measure(_ name: String, in entries: @autoclosure () throws -> AnySequence<OSLogEntry>) rethrows {
        let start = Date()
        var firstAfter: TimeInterval?, first = "", count = 0
        for entry in try entries() {
            firstAfter = firstAfter ?? Date().timeIntervalSince(start)
            guard let entry = entry as? OSLogEntryLog, entry.subsystem == "TrailLog.taps" else { continue }
            if count == 0 {
                first = entry.composedMessage
            }
            count += 1
        }
        let took = Date().timeIntervalSince(start)
        note("log-store \(name)", String(
            format: "first line after %.2f s, all after %.2f s, %d lines of the test's, the first of them \"%@\"",
            firstAfter ?? took, took, count, first,
        ))
    }

    /// The second menu, at its full height.
    @MainActor
    private func openTools(_ arguments: String...) -> XCUIApplication {
        let app = launched(["-openDebugMenu", "YES"] + arguments)
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        pullUp(app, "Trail tools")
        return app
    }

    /// Something on the screen whose words hold `text`: a line of the log, or of a part.
    @MainActor
    private func line(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .staticText).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// Scrolls until `element` can be pressed.
    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        for _ in 1 ... 10 {
            if element.exists, element.isHittable {
                break
            }
            app.swipeUp(velocity: .slow)
        }
        return element
    }
}
