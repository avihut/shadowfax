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
        LogReader(lines: { [self] in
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
        let read = try await Readings().reader([line("one"), line("two"), line("three")]).read()

        #expect(read.lines.map(\.message) == ["three", "two", "one"])
        #expect(read.total == 3 && read.ownTotal == 3)
    }

    @Test func `a line the app's rule drops is nowhere, and one it rewrites is only as rewritten`() async throws {
        let reader = Readings().reader([line("token=abc", category: "auth"), line("pin 1234"), line("hello")]) {
            $0.category == "auth" ? nil : $0.message.replacing(/\d+/, with: "…")
        }

        let read = try await reader.read()
        let report = try await reader.report()

        #expect(read.lines.map(\.message) == ["hello", "pin …"])
        #expect(read.total == 2 && read.ownTotal == 2)
        for query in ["token", "auth", "1234"] {
            #expect(read.shown(.all, query: query).isEmpty, "\(query)")
        }
        #expect(!report.contains("token") && !report.contains("auth") && !report.contains("1234"))
    }

    @Test func `each of the app's and Apple's keeps its own newest lines, so that one can't crowd out the other`()
        async throws {
        let own = (0 ..< 5).map { line("own \($0)") }
        let system = (0 ..< 10000).map { line("system \($0)", isOwn: false) }

        let read = try await Readings().reader(own + system).read()

        #expect(read.total == 10005 && read.ownTotal == 5)
        #expect(read.lines.count == LogReader.limit + 5)
        #expect(read.lines.first?.message == "system 9999")
        #expect(read.lines.last?.message == "own 0")
    }

    @Test func `a report holds the app's own lines as text, and says when older ones are left out`() async throws {
        let lines = (0 ..< LogReader.limit + 3).map { line("line \($0)", category: "sync") }
        let apple = line("apple's", isOwn: false)

        let report = try await Readings().reader(lines + [apple]).report()

        let written = report.split(separator: "\n")
        #expect(written.count == LogReader.limit + 1)
        // The numbers are written as the machine writes them, so the sentence is asked for and not spelled.
        #expect(written.first.map(String.init) == String(localized: DiagnosticsWords.newest(2000, of: 2003)))
        #expect(written[1].hasSuffix(" Notice [sync] line 2002"))
        #expect(written.last?.hasSuffix(" line 3") == true)
        #expect(!report.contains("apple's"))
    }

    @Test func `a line as text has its time, its level, its category where it has one, and its message`() {
        let time = line("x", at: 7.25).time

        #expect(time.wholeMatch(of: /\d\d:\d\d:07\.250/) != nil, "\(time)")
        let failed = LogReader.written(line("It failed", at: 7.25, .error, category: "maps"))
        #expect(failed == "\(time) Error [maps] It failed")
        #expect(LogReader.written(line("Bare", at: 7.25, .fault, category: "")) == "\(time) Fault Bare")
        #expect(LogReader.written(line("Odd", at: 7.25, .undefined, category: "")) == "\(time) Odd")
    }

    @Test func `a report with no line says so`() async throws {
        let report = try await Readings().reader([line("apple's", isOwn: false)]).report()

        #expect(report == "The app has written nothing to its log since this launch.")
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
        let read = LogRead(lines: lines, total: 4, ownTotal: 2)

        #expect(read.shown(.all, query: "").count == 4)
        #expect(read.shown(.errors, query: "").map(\.message) == ["it broke", "it is gone"])
        #expect(read.shown(.own, query: "").map(\.message) == ["Café is open", "it broke"])
        #expect(read.shown(.all, query: "cafe").map(\.message) == ["Café is open"])
        #expect(read.shown(.all, query: "PLACES").map(\.message) == ["Café is open"])
        #expect(read.shown(.errors, query: "gone").map(\.message) == ["it is gone"])
        #expect(read.shown(.own, query: "quiet").isEmpty)
    }

    @Test func `a cancelled reading stops where it is`() async {
        let read = Mutex(0)
        let endless = LogReader(lines: {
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

/// The store of this very process, as an iPhone's app reads its own.
struct LogStoreTests {
    /// What the system masks as private is not asked about here: whether it does is the system's choice for a process,
    /// and in the tests' own it shows it. The reader takes each message as the store gives it.
    @Test func `ten thousand lines are read from the system's store, newest first, with their level`() async throws {
        let mark = UUID().uuidString
        let logger = Logger(subsystem: "shadowfax.test", category: mark)
        for number in 0 ..< 10000 {
            logger.notice("line \(number, privacy: .public)")
        }
        logger.error("the last")
        let reader = LogReader(trim: { $0.category == mark ? $0.message : nil })

        let start = ContinuousClock.now
        let read = try await reader.read()
        let took = ContinuousClock.now - start

        // The number is for the task's report, and is not judged here: a busy runner would decide it.
        print("10,000 lines were read from the log's store in \(took)")
        #expect(read.total == 10001 && read.ownTotal == read.total)
        #expect(read.lines.count == LogReader.limit)
        #expect(read.lines.prefix(2).map(\.message) == ["the last", "line 9999"])
        #expect(read.lines.prefix(2).map(\.level) == [.error, .notice])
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

    @Test func `a report reads the log when it makes the part, and not as it collects`() async throws {
        let logs = Logs(reader: readings.reader())

        let menu = Shadowfax(title: nil, lock: lock(.simulator)) { logs }
        menu.attach()
        let parts = menu.reportDraft(startingWith: ReportDraft()).parts
        #expect(readings.made == 0)

        let part = try #require(parts.first)
        #expect(parts.count == 1 && part.title == "Log since this launch" && !part.isOffered)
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

        #expect(model.read == nil && model.failure == nil)
    }

    @Test func `the screen has the lines and their text, or the words of what went wrong`() async {
        let model = LogScreenModel(reader: readings.reader([line("one"), line("two")]))
        let broken = LogScreenModel(reader: LogReader(lines: { throw Unreadable() }))

        await model.load()
        await broken.load()

        #expect(model.read?.total == 2 && model.failure == nil)
        #expect(model.text.split(separator: "\n").map { $0.suffix(3) } == ["two", "one"])
        #expect(broken.read == nil && broken.failure == "The store said no.")
    }
}
