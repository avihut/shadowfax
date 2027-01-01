// For the log's tap test, and for nothing an app that adds Shadowfax would write.
#if TRAIL_LOG_MENU
    import OSLog
    import Shadowfax
    import SwiftUI

    /// With `-TrailLogCount YES`, a row that says whose lines the newest of the log are. Without it, no row.
    struct LogCount: DebugExtension {
        var rows: some View {
            if UserDefaults.standard.bool(forKey: "TrailLogCount") {
                LogCountRow()
            }
        }
    }

    private struct LogCountRow: View {
        @State private var count: String?

        var body: some View {
            Text(count ?? "Counting the log")
                .accessibilityIdentifier("tools.logCount")
                .task {
                    // No earlier number while the log is counted again, and none from a count that was left.
                    count = nil
                    let counted = await Self.count()
                    if !Task.isCancelled {
                        count = counted
                    }
                }
        }

        /// The sample's own reading, of as many lines as the log's screen holds. The app's are told by its subsystem.
        @concurrent
        private static func count() async -> String {
            guard let entries = try? OSLogStore(scope: .currentProcessIdentifier).getEntries() else {
                return "The log couldn't be read"
            }
            var isOwn: [Bool] = []
            for case let entry as OSLogEntryLog in entries {
                isOwn.append(entry.subsystem == "TrailLog")
            }
            let newest = isOwn.suffix(2000)
            let own = newest.count { $0 }
            let after = newest.reversed().prefix { !$0 }.count
            return "\(own) of the newest \(newest.count) lines are Trail Log's, \(after) are Apple's after its last"
        }
    }
#endif
