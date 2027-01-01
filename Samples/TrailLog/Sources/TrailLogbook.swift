// What Trail Log writes to Apple's log, as any app might. It knows nothing of Shadowfax, whose menu reads these
// lines when asked. The trips and what is said of them are made up.
import os

enum TrailLogbook {
    static func launched(trips: Int) {
        let subsystem = "TrailLog"
        Logger(subsystem: subsystem, category: "app").notice("Launched Trail Log")
        Logger(subsystem: subsystem, category: "store").notice("Opened the store with \(trips, privacy: .public) trips")
        Logger(subsystem: subsystem, category: "sync").notice("Pull started")
        Logger(subsystem: subsystem, category: "maps")
            .error("Tile 14/8712/5411 failed: the network connection was lost.")
        Logger(subsystem: subsystem, category: "store")
            .fault("Trip 4F2A has an end before its start. Kept as read.")
    }
}
