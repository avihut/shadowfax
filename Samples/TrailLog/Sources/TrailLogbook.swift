// What Trail Log writes to Apple's log, as any app might. It knows nothing of Shadowfax, whose menu reads these
// lines when asked. The trips and what is said of them are made up.
import Foundation
import os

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
