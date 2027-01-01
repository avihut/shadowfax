import Foundation
import OSLog
@testable import Shadowfax
@testable import ShadowfaxDiagnostics
import SwiftUI
import Synchronization
import Testing

/// A made-up line.
func line(
    _ message: String,
    at second: Double = 0,
    _ level: OSLogEntryLog.Level = .notice,
    category: String = "app",
    isOwn: Bool = true,
) -> LogLine {
    LogLine(
        date: Date(timeIntervalSinceReferenceDate: second), level: level,
        subsystem: isOwn ? "com.example.app" : "com.apple.network", category: category, message: message, isOwn: isOwn,
    )
}

/// Counts the times the log is read.
private final class Readings: Sendable {
    private let count = Mutex(0)

    var made: Int {
        count.withLock(\.self)
    }

    func reader(
        _ lines: [LogLine] = [line("one")],
        trim: @escaping @Sendable (LogLine) -> String? = { $0.message },
    ) -> LogReader {
        LogReader(lines: { [self] _ in
            count.withLock { $0 += 1 }
            return AnySequence(lines)
        }, trim: trim)
    }
}

struct Unreadable: LocalizedError {
    var errorDescription: String? {
        "The store said no."
    }
}

struct LogReaderTests {
    @Test func `the lines come newest first, the last written first`() async throws {
        let read = try await Readings().reader([line("one"), line("two"), line("three")]).read().lines

        #expect(read.map(\.message) == ["three", "two", "one"])
    }

    @Test func `a line the app's rule drops is nowhere, and one it rewrites is only as rewritten`() async throws {
        let reader = Readings().reader([line("token=abc", category: "auth"), line("pin 1234"), line("hello")]) {
            $0.category == "auth" ? nil : $0.message.replacing(/\d+/, with: "…")
        }

        let read = try await reader.read().lines
        let report = try await reader.report()

        #expect(read.map(\.message) == ["hello", "pin …"])
        for query in ["token", "auth", "1234"] {
            #expect(read.shown(.all, query: query).isEmpty, "\(query)")
        }
        #expect(report.hasPrefix("The last 2 lines, since "))
        #expect(!report.contains("token") && !report.contains("auth") && !report.contains("1234"))
    }

    @Test func `a reading takes the newest two thousand, and says since when it has them`() async throws {
        let lines = (0 ..< LogReader.limit + 3).map { line("line \($0)", at: Double($0), category: "sync") }

        let read = try await Readings().reader(lines).read().lines
        let report = try await Readings().reader(lines).report()

        #expect(read.count == LogReader.limit)
        #expect(read.first?.message == "line 2002" && read.last?.message == "line 3")
        let written = report.split(separator: "\n")
        #expect(written.count == LogReader.limit + 1)
        // The oldest line that is there, not the oldest there was. The number is written as the machine writes it.
        let since = lines[3].since
        #expect(written.first.map(String.init) == String(localized: DiagnosticsWords.lastLines(2000, since: since)))
        #expect(written[1].hasSuffix(" Notice [sync] line 2002"))
    }

    @Test func `a line handed over twice is there once, and the same words written again are there again`()
        async throws {
        let read = try await Readings().reader([
            line("one", at: 1), line("one", at: 1), line("one", at: 2), line("two", at: 2), line("two", at: 2, .error),
        ]).read().lines

        #expect(read.map(\.message) == ["two", "two", "one", "one"])
    }

    @Test func `the two thousand are lines that are shown, however many the app's rule drops`() async throws {
        let lines = (0 ..< 5 * LogReader.limit)
            .map { line("line \($0)", category: $0.isMultiple(of: 4) ? "kept" : "no") }

        let read = try await Readings().reader(lines) { $0.category == "no" ? nil : $0.message }.read().lines
        let few = try await Readings().reader(lines) { $0.message == "line 0" ? $0.message : nil }.read().lines

        #expect(read.count == LogReader.limit)
        #expect(read.first?.message == "line 9996" && read.last?.message == "line 2000")
        #expect(few.map(\.message) == ["line 0"], "the oldest line, behind all that are dropped")
    }

    @Test func `since when has the day too where that isn't today, as the person writes it`() {
        let now = line("now", at: Date.now.timeIntervalSinceReferenceDate)
        let old = line("old", at: Date.now.timeIntervalSinceReferenceDate - 3 * 24 * 60 * 60)

        #expect(now.since == now.date.formatted(date: .omitted, time: .shortened))
        #expect(old.since == old.date.formatted(date: .numeric, time: .shortened))
    }

    @Test func `a report asks for the app's own lines, and holds no other`() async throws {
        let asked = Mutex<[Bool]>([])
        let reader = LogReader(lines: { ownOnly in
            asked.withLock { $0.append(ownOnly) }
            return AnySequence([line("mine"), line("apple's", isOwn: false)])
        })

        let report = try await reader.report()
        let screen = try await reader.read().lines

        #expect(report.hasPrefix("The last line, since "))
        #expect(report.hasSuffix("[app] mine") && !report.contains("apple's"))
        #expect(screen.map(\.message) == ["apple's", "mine"])
        #expect(asked.withLock(\.self) == [true, false])
    }

    @Test func `a line as text has its time, its level, its category where it has one, and its message`() {
        let time = line("x", at: 7.25).time

        #expect(time.wholeMatch(of: /\d\d:\d\d:07\.250/) != nil, "\(time)")
        let failed = LogReader.written(line("It failed", at: 7.25, .error, category: "maps"))
        #expect(failed == "\(time) Error [maps] It failed")
        #expect(LogReader.written(line("Bare", at: 7.25, .fault, category: "")) == "\(time) Fault Bare")
        #expect(LogReader.written(line("Odd", at: 7.25, .undefined, category: "")) == "\(time) Odd")
    }

    @Test func `where nothing was written, the part and the screen say so`() async throws {
        // Apple's lines are not the app's writing: a report has none to have left out.
        let report = try await Readings().reader([line("apple's", isOwn: false)]) { _ in nil }.report()
        let screen = try await Readings().reader([]) { _ in nil }.read()

        #expect(report == "The app has written nothing to its log since this launch.")
        #expect(screen.lines.isEmpty && !screen.isAllLeftOut)
        #expect(String(localized: screen.nothing) == report)
    }

    @Test func `where the app's rule left out every line, the part and the screen say that, and no more`()
        async throws {
        let reader = Readings().reader([line("token=abc"), line("pin 1234")]) { _ in nil }

        let report = try await reader.report()
        let screen = try await reader.read()

        #expect(report == "The app’s own rules left out every line.")
        #expect(screen.lines.isEmpty && screen.isAllLeftOut)
        #expect(String(localized: screen.nothing) == report)
    }

    @Test func `on the screen Apple's lines count, so a rule that drops them all has left every line out`(
    ) async throws {
        let reader = Readings().reader([line("apple's", isOwn: false)]) { _ in nil }

        let screen = try await reader.read()
        let report = try await reader.report()

        #expect(screen.lines.isEmpty && screen.isAllLeftOut)
        #expect(report == "The app has written nothing to its log since this launch.")
    }

    @Test func `a log that can't be read is neither: the part and the screen fail`() async {
        let reader = LogReader(lines: { _ in throw Unreadable() })

        await #expect(throws: Unreadable.self) { try await reader.report() }
        await #expect(throws: Unreadable.self) { try await reader.read() }
    }

    @Test(arguments: [
        ("com.example.app", "Anything", true),
        ("a.library", "SomeLibrary", true),
        ("com.apple.network", "App", false),
        ("", "App", true),
        ("", "App.debug.dylib", true),
        ("", "CFNetwork", false),
    ])
    func `the app's own is what the app and its libraries wrote`(subsystem: String, sender: String, isOwn: Bool) {
        #expect(LogLine.isOwn(subsystem: subsystem, sender: sender, app: "App") == isOwn)
    }

    @Test func `the filters take the errors and faults, or the app's own, and the search reads words and categories`() {
        let lines = [
            line("Café is open", category: "places"),
            line("it broke", .error),
            line("it is gone", .fault, isOwn: false),
            line("quiet", .info, isOwn: false),
        ]
        #expect(lines.shown(.all, query: "").count == 4)
        #expect(lines.shown(.errors, query: "").map(\.message) == ["it broke", "it is gone"])
        #expect(lines.shown(.own, query: "").map(\.message) == ["Café is open", "it broke"])
        #expect(lines.shown(.all, query: "cafe").map(\.message) == ["Café is open"])
        #expect(lines.shown(.all, query: "PLACES").map(\.message) == ["Café is open"])
        #expect(lines.shown(.errors, query: "gone").map(\.message) == ["it is gone"])
        #expect(lines.shown(.own, query: "quiet").isEmpty)
    }

    @Test func `a cancelled reading stops where it is`() async {
        let read = Mutex(0)
        let endless = LogReader(lines: { _ in
            AnySequence(sequence(first: 0) { $0 + 1 }.lazy.map { place in
                read.withLock { $0 = place }
                return line("again")
            })
        })
        let reading = Task { try await endless.read() }
        while read.withLock(\.self) < 100 {
            await Task.yield()
        }

        reading.cancel()

        await #expect(throws: CancellationError.self) { try await reading.value }
    }
}

#if canImport(AppKit)
    import AppKit

    /// A view on a screen of the Mac's, which is where its `.task` runs.
    @MainActor
    private final class Screen {
        private let window: NSWindow

        init(_ view: some View) {
            _ = NSApplication.shared
            let host = NSHostingView(rootView: view)
            host.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
            window = NSWindow(contentRect: host.frame, styleMask: [], backing: .buffered, defer: false)
            window.contentView = host
            settle()
        }

        func settle() {
            for _ in 1 ... 3 {
                window.contentView?.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            }
        }

        func close() {
            window.contentView = nil
            settle()
        }
    }
#endif

@MainActor
struct LogsWhenReadTests {
    private let readings = Readings()

    @Test func `no log is read at the launch, at the menu's opening, or by its row, only by the log's screen`() {
        let logs = Logs(reader: readings.reader())
        let menu = Shadowfax(title: nil, lock: lock(.simulator)) { logs }
        let stage = Stage()

        stage.attach(menu)
        menu.open()
        #expect(readings.made == 0)

        #if canImport(AppKit)
            let shown = Screen(MenuView(menu: menu) {})
            #expect(readings.made == 0, "the menu with its row")
            shown.close()
        #endif
        menu.close()
        stage.gone()
        #expect(readings.made == 0)

        #if canImport(AppKit)
            let screen = Screen(LogsScreen(reader: readings.reader()))
            #expect(readings.made == 1)
            screen.close()
            #expect(readings.made == 1)
        #endif
    }

    #if canImport(AppKit)
        @Test func `leaving the log's screen stops the reading`() async throws {
            let lines = Mutex(0)
            let screen = Screen(LogsScreen(reader: LogReader(lines: { _ in
                AnySequence(sequence(first: 0) { $0 + 1 }.lazy.map { place in
                    lines.withLock { $0 = place }
                    return line("again")
                })
            })))
            #expect(await soon { lines.withLock(\.self) > 100 })

            screen.close()
            try await Task.sleep(for: .milliseconds(100))
            let stopped = lines.withLock(\.self)
            try await Task.sleep(for: .milliseconds(100))

            #expect(lines.withLock(\.self) == stopped)
        }
    #endif

    @Test func `a report reads the log when it makes the part, and not as it collects`() async throws {
        let logs = Logs(reader: readings.reader())

        let menu = Shadowfax(title: nil, lock: lock(.simulator)) { logs }
        menu.attach()
        let parts = menu.reportDraft(startingWith: ReportDraft()).parts
        #expect(readings.made == 0)

        let part = try #require(parts.first)
        #expect(parts.count == 1 && part.title == "Log" && !part.isOffered)
        guard case let .text(text) = try await part.content() else {
            Issue.record("the part isn't text")
            return
        }
        #expect(text.hasSuffix("[app] one"))
        #expect(readings.made == 1)
    }

    @Test func `where the app only offers the log, it is read when asked for`() {
        var draft = ReportDraft()

        Logs(offered: true, reader: readings.reader()).collect(into: &draft)

        #expect(draft.parts.map(\.isOffered) == [true])
        #expect(readings.made == 0)
    }

    @Test func `in a customer's install nothing is read`() {
        let menu = Shadowfax(title: nil, lock: lock(.appStore)) { Logs(reader: readings.reader()) }
        menu.attach()

        #expect(menu.reportDraft(startingWith: ReportDraft()).parts.isEmpty)
        menu.open()
        #expect(readings.made == 0)
    }

    @Test func `the screen's reading that is cancelled leaves it as it was`() async {
        let model = LogScreenModel(reader: readings.reader())

        let reading = Task { await model.load() }
        reading.cancel()
        await reading.value

        #expect(model.lines == nil && model.failure == nil)
    }

    @Test func `the screen has the lines and their text, or the words of what went wrong`() async {
        let model = LogScreenModel(reader: readings.reader([line("one"), line("two")]))
        let broken = LogScreenModel(reader: LogReader(lines: { _ in throw Unreadable() }))

        await model.load()
        await broken.load()

        #expect(model.lines?.count == 2 && model.failure == nil)
        // The share's text says how far back it goes too.
        let written = model.text?.split(separator: "\n") ?? []
        #expect(written.first?.hasPrefix("The last 2 lines, since ") == true)
        #expect(written.dropFirst().map { $0.suffix(3) } == ["two", "one"])
        #expect(broken.lines == nil && broken.failure == "The store said no.")
    }

    @Test func `the screen's model says which nothing it has`() async {
        let none = LogScreenModel(reader: readings.reader([]))
        let leftOut = LogScreenModel(reader: readings.reader([line("one")]) { _ in nil })

        await none.load()
        await leftOut.load()

        #expect(none.lines?.isEmpty == true && none.text == nil)
        #expect(none.nothing.key == DiagnosticsWords.noLinesDetail.key)
        #expect(leftOut.lines?.isEmpty == true && leftOut.text == nil)
        #expect(leftOut.nothing.key == DiagnosticsWords.allLeftOut.key)
    }
}
