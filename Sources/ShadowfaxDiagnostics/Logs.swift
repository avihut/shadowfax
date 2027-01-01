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
/// The app writes nothing new: the lines are what it already writes to Apple's log, with `Logger`, `os_log` or
/// `NSLog`. What `print` writes is not in that log. The system hands an app only the lines of its current run, so
/// the lines before a crash are not there after it. Each message is as the system hands it over: nothing that it
/// masks as private is unmasked. The system decides that for each process, so write nothing to the log that must not
/// be read, or keep it out with `trim`.
///
/// **Nothing is read until it is asked for**: when the log's screen is opened, and when a report is started. The menu
/// opening reads nothing. Reading stops when the screen or the composer closes. In a customer's install nothing is
/// read.
///
/// The screen holds the newest 2,000 lines of the app's own, and the newest 2,000 of Apple's frameworks in the app,
/// newest first. A report holds the app's own only.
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

    /// The last lines of the app's own, newest first. They are read after the report is collected, off the main
    /// actor.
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

    /// The time of day on the phone's clock, to the millisecond.
    var time: String {
        Self.clock.format(date)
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
struct LogRead: Sendable {
    /// Newest first, at most the limit of the app's own and as many of the rest.
    let lines: [LogLine]
    /// All the lines there were after the app's rule, those past the limit too.
    let total: Int
    let ownTotal: Int
}

/// Reads the log, off the main actor, and only when it is asked.
struct LogReader: Sendable {
    // shortcut: a fixed limit, and the older lines are left out, which the screen and the report say. The real thing
    // lets the app name it.
    static let limit = 2000

    /// The lines, oldest first. A test says its own.
    var lines: @Sendable () throws -> AnySequence<LogLine> = LogReader.system
    var trim: @Sendable (LogLine) -> String? = { $0.message }

    /// Throws `CancellationError` when its task is cancelled, and stops reading there.
    @concurrent
    func read() async throws -> LogRead {
        try Task.checkCancellation()
        var own = Newest(), others = Newest()
        for (place, line) in try lines().enumerated() {
            try Task.checkCancellation()
            guard let message = trim(line) else { continue }
            if line.isOwn {
                own.add(line.saying(message), at: place)
            } else {
                others.add(line.saying(message), at: place)
            }
        }
        let kept = (own.last + others.last).sorted { $0.place > $1.place }
        return LogRead(lines: kept.map(\.line), total: own.count + others.count, ownTotal: own.count)
    }

    /// The text of the report's part: the app's own lines, newest first.
    @concurrent
    func report() async throws -> String {
        let read = try await read()
        let own = read.lines.filter(\.isOwn)
        if own.isEmpty {
            return String(localized: DiagnosticsWords.noLinesDetail)
        }
        var text = own.count < read.ownTotal
            ? [String(localized: DiagnosticsWords.newest(own.count, of: read.ownTotal))]
            : []
        text += own.map(Self.written)
        return text.joined(separator: "\n")
    }

    /// One line as text: `09:41:07.120 Error [maps] Tile 14 failed`.
    static func written(_ line: LogLine) -> String {
        let category = line.category.isEmpty ? "" : "[\(line.category)]"
        return [line.time, line.levelName, category, line.message].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The store of this process: nothing of another app or of an earlier run, and no entitlement.
    @Sendable
    static func system() throws -> AnySequence<LogLine> {
        let app = Bundle.main.executableURL?.lastPathComponent ?? ""
        let entries = try OSLogStore(scope: .currentProcessIdentifier).getEntries()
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

    /// The newest lines of those added, up to the limit, and how many were added.
    private struct Newest {
        private var held: [(place: Int, line: LogLine)] = []
        private(set) var count = 0

        mutating func add(_ line: LogLine, at place: Int) {
            count += 1
            held.append((place, line))
            // Cut at twice the limit, so that the cutting costs little for each line.
            if held.count == 2 * LogReader.limit {
                held.removeFirst(LogReader.limit)
            }
        }

        var last: [(place: Int, line: LogLine)] {
            Array(held.suffix(LogReader.limit))
        }
    }
}
