import Foundation
import OSLog
import Shadowfax
import SwiftUI

/// The app's own log: a screen in the menu with search and levels, and the last lines in a report.
///
/// ```swift
/// Logs()
/// ```
///
/// The app writes nothing new: the lines are what it already writes to Apple's log, with `Logger` or `os_log`.
/// What `print` writes is not in that log. What `NSLog` writes is handed over as Foundation's line and not the app's,
/// with its words masked, as seen on a Mac. The system hands an app only the lines of its current run, so the lines
/// before a crash are not there after it. Each message is as the system hands it over: nothing that it
/// masks as private is unmasked. The system decides that for each process, so write nothing to the log that must not
/// be read, or keep it out with `trim`.
///
/// **Nothing is read until it is asked for**: when the log's screen is opened, and when a report is started. The menu
/// opening reads nothing. Reading stops when the screen or the composer closes. In a customer's install nothing is
/// read.
///
/// A reading takes the newest 2,000 lines, newest first, and says since when it has them, so that nobody takes it
/// for the whole run. The screen takes Apple's frameworks' lines in the app too, and a report the app's own only.
/// The system takes a few seconds to hand over the first line, however few there are (measured on a Mac), and the
/// screen says that it is reading meanwhile.
///
/// **Keeping lines out.** `trim` says for each line what stands in its place, and `nil` leaves the line out. It runs
/// as the log is read, before anything is shown or kept: a line it drops is not on the screen, not counted, not found
/// by the search and not in a report.
///
/// ```swift
/// Logs(trim: { line in
///     line.category == "auth" ? nil : line.message.replacing(/token=\S+/, with: "token=…")
/// })
/// ```
public struct Logs: DebugExtension {
    private let isOffered: Bool
    private let reader: LogReader

    /// - Parameters:
    ///   - offered: With `true` the log is only offered to a report, and goes when the reporter asks for it. The
    ///     composer neither shows nor sends an offered part yet. Without it the log is in every report, where the
    ///     reporter can read it and remove it.
    ///   - trim: For each line, what stands in place of its message, or nil to leave the line out. It runs off the
    ///     main actor.
    public init(offered: Bool = false, trim: @escaping @Sendable (LogLine) -> String? = { $0.message }) {
        self.init(offered: offered, reader: LogReader(trim: trim))
    }

    init(offered: Bool = false, reader: LogReader) {
        isOffered = offered
        self.reader = reader
    }

    /// The row "Logs", which opens the log.
    public var rows: some View {
        NavigationLink {
            LogsScreen(reader: reader)
        } label: {
            Text(DiagnosticsWords.logs)
        }
        .accessibilityIdentifier("menu.logs")
    }

    /// The newest lines of the app's own, newest first, and since when. They are read after the report is collected,
    /// off the main actor.
    public func collect(into report: inout ReportDraft) {
        let title = String(localized: DiagnosticsWords.logPart)
        let make: @MainActor () async throws -> String = { [reader] in try await reader.report() }
        if isOffered {
            report.offer(title, make)
        } else {
            report.add(title, make)
        }
    }
}

/// One line of the app's log, as ``Logs`` hands it to the app's trimming rule.
public struct LogLine: Sendable {
    /// When it was written.
    public let date: Date
    /// How serious its writer said it is.
    public let level: OSLogEntryLog.Level
    /// The writer's subsystem, such as the app's bundle identifier. Empty where the writer named none.
    public let subsystem: String
    /// The writer's category. Empty where the writer named none.
    public let category: String
    /// What was written, as the system hands it over.
    public let message: String
    /// Written by the app or a library in it, and not by one of Apple's frameworks.
    let isOwn: Bool

    var isError: Bool {
        level == .error || level == .fault
    }

    /// The same line with what the app's rule put in place of its message.
    func saying(_ message: String) -> LogLine {
        LogLine(date: date, level: level, subsystem: subsystem, category: category, message: message, isOwn: isOwn)
    }

    /// Whether it is `other` handed over again: all of it the same, the time to the last digit too.
    func repeats(_ other: LogLine?) -> Bool {
        date == other?.date && message == other?.message && level == other?.level
            && subsystem == other?.subsystem && category == other?.category
    }

    /// The time of day on the phone's clock, to the millisecond.
    var time: String {
        Self.clock.format(date)
    }

    /// When it was written, as the person writes a time, with the day where that isn't today.
    var since: String {
        date.formatted(date: Calendar.current.isDateInToday(date) ? .omitted : .numeric, time: .shortened)
    }

    private static let clock = Date.VerbatimFormatStyle(
        format: """
        \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\
        \(second: .twoDigits).\(secondFraction: .fractional(3))
        """,
        locale: Locale(identifier: "en_US_POSIX"),
        timeZone: .autoupdatingCurrent,
        calendar: Calendar(identifier: .gregorian),
    )

    var levelName: String {
        let name: LocalizedStringResource? = switch level {
        case .debug: DiagnosticsWords.debug
        case .info: DiagnosticsWords.info
        case .notice: DiagnosticsWords.notice
        case .error: DiagnosticsWords.error
        case .fault: DiagnosticsWords.fault
        default: nil
        }
        return name.map { String(localized: $0) } ?? ""
    }
}

extension LogLine {
    // shortcut: a line with no subsystem from a framework of the app's own counts as not the app's. The real thing
    // knows every binary inside the app.
    /// Whether a line is the app's and not Apple's. A library of the app's names a subsystem of its own. With none
    /// named, the line is the app's when the app's own program wrote it: `sender` is the name of the program or
    /// framework that did, and a debug build of Xcode's keeps the app's code in a library of its own.
    static func isOwn(subsystem: String, sender: String, app: String) -> Bool {
        subsystem.isEmpty ? sender == app || sender == "\(app).debug.dylib" : !subsystem.hasPrefix("com.apple.")
    }
}

/// What one reading of the log gave.
struct LogRead {
    /// Newest first, as the app's rule left them.
    let lines: [LogLine]
    /// The rule had lines to judge and left none.
    let isAllLeftOut: Bool

    /// What is said where there is no line. A log that can't be read is not this: the reading throws.
    var nothing: LocalizedStringResource {
        isAllLeftOut ? DiagnosticsWords.allLeftOut : DiagnosticsWords.noLinesDetail
    }
}

/// Reads the log, off the main actor, and only when it is asked.
struct LogReader: Sendable {
    // shortcut: the limit is fixed, and what is older is left out, which the screen and the report say by the time
    // they go back to. The real thing lets the app name it.
    /// Two thousand lines: as text about what a person still searches and scrolls, and a report still carries lightly.
    static let limit = 2000

    // shortcut: the whole run is read forwards and the newest are kept. Reading backwards from now would stop sooner,
    // but the store ignores `.reverse` and a position on a Mac: both gave every line, oldest first.
    /// The lines of this run, oldest first: all, or with `ownOnly` at least all of the app's own. A test says its own.
    var lines: @Sendable (_ ownOnly: Bool) throws -> AnySequence<LogLine> = LogReader.system
    var trim: @Sendable (LogLine) -> String? = { $0.message }

    /// The newest lines, newest first, after the app's rule. Throws `CancellationError` when its task is cancelled,
    /// and stops there, though not while the system is still opening the store.
    @concurrent
    func read(ownOnly: Bool = false) async throws -> LogRead {
        try Task.checkCancellation()
        var newest: [LogLine] = []
        var last: LogLine?
        var hasAny = false
        for line in try lines(ownOnly) {
            try Task.checkCancellation()
            // The system's store now and then hands a line over twice, seen while an app wrote many.
            guard !line.repeats(last) else { continue }
            last = line
            guard !ownOnly || line.isOwn else { continue }
            hasAny = true
            guard let message = trim(line) else { continue }
            newest.append(line.saying(message))
            // Cut at twice the limit, so that the cutting costs little for each line.
            if newest.count == 2 * Self.limit {
                newest.removeFirst(Self.limit)
            }
        }
        return LogRead(lines: newest.suffix(Self.limit).reversed(), isAllLeftOut: hasAny && newest.isEmpty)
    }

    /// The text of the report's part: since when, and the app's own lines.
    @concurrent
    func report() async throws -> String {
        let read = try await read(ownOnly: true)
        return Self.text(of: read.lines) ?? String(localized: read.nothing)
    }

    /// The lines as text, under the line that says since when. Nil with no line.
    static func text(of lines: [LogLine]) -> String? {
        summary(of: lines).map { ([String(localized: $0)] + lines.map(written)).joined(separator: "\n") }
    }

    /// "The last 214 lines, since 09:12", for lines newest first. Nil with no line.
    static func summary(of lines: [LogLine]) -> LocalizedStringResource? {
        lines.last.map { DiagnosticsWords.lastLines(lines.count, since: $0.since) }
    }

    /// One line as text: `09:41:07.120 Error [maps] Tile 14 failed`.
    static func written(_ line: LogLine) -> String {
        let category = line.category.isEmpty ? "" : "[\(line.category)]"
        return [line.time, line.levelName, category, line.message].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The store of this process: nothing of another app or of an earlier run, and no entitlement.
    @Sendable
    static func system(ownOnly: Bool) throws -> AnySequence<LogLine> {
        let app = Bundle.main.executableURL?.lastPathComponent ?? ""
        // Apple's are left out by the store where they aren't wanted: fewer lines are handed over. A line with no
        // subsystem comes through, and `isOwn` decides about it.
        let predicate = ownOnly ? NSPredicate(format: "NOT (subsystem BEGINSWITH %@)", "com.apple.") : nil
        let entries = try OSLogStore(scope: .currentProcessIdentifier).getEntries(matching: predicate)
        return AnySequence(entries.lazy.compactMap { entry in
            (entry as? OSLogEntryLog).map { entry in
                LogLine(
                    date: entry.date,
                    level: entry.level,
                    subsystem: entry.subsystem,
                    category: entry.category,
                    message: entry.composedMessage,
                    isOwn: LogLine.isOwn(subsystem: entry.subsystem, sender: entry.sender, app: app),
                )
            }
        })
    }
}
