// What Trail Log writes to Apple's log, as any app might. It knows nothing of Shadowfax, whose menu reads these
// lines when asked. The trips and what is said of them are made up.
import Foundation
import os
import OSLog

enum TrailLogbook {
    static func launched(trips: Int) {
        let subsystem = "TrailLog"
        // For a tap test that times a long log: `-TrailLogLines 10000` writes that many more, ahead of the others.
        let filler = Logger(subsystem: subsystem, category: "filler")
        for number in 0 ..< max(0, UserDefaults.standard.integer(forKey: "TrailLogLines")) {
            filler.notice("Point \(number, privacy: .public) of a made-up route")
        }
        Logger(subsystem: subsystem, category: "app").notice("Launched Trail Log")
        Logger(subsystem: subsystem, category: "store").notice("Opened the store with \(trips, privacy: .public) trips")
        Logger(subsystem: subsystem, category: "sync").notice("Pull started")
        Logger(subsystem: subsystem, category: "maps")
            .error("Tile 14/8712/5411 failed: the network connection was lost.")
        Logger(subsystem: subsystem, category: "store")
            .fault("Trip 4F2A has an end before its start. Kept as read.")
    }
}

#if TRAIL_LOG_MENU
    import Shadowfax
    import SwiftUI

    /// For the tap test that asks, by `-TrailLogCount YES`: whose lines the newest of the log are. Without it, no row.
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
                .task { count = await Self.count() }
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
