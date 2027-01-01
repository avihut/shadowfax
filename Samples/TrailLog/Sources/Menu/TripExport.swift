// Trail Log's export: a file made for this one time, a trip at a time, so that there is progress to see.
#if TRAIL_LOG_MENU
    import Foundation
    import Shadowfax

    struct NoTrips: LocalizedError {
        var errorDescription: String? {
            "There are no trips to export."
        }
    }

    enum TripExport {
        /// Writes the trips into a file of its own in the temporary folder, and stops when its task is cancelled. A
        /// trip in `leftOut` is not written, and is named as missing.
        @MainActor
        static func write(
            _ trips: [Trip], to name: String, leftOut: [Trip.ID] = [], progress: ActionProgress,
        ) async throws -> ActionEnding {
            if trips.isEmpty {
                throw NoTrips()
            }
            var lines = ["name,kilometres,climb"]
            var missing: [String] = []
            for (index, trip) in trips.enumerated() {
                try await Task.sleep(for: .seconds(TapsSetup.secondsPerTrip)) // as if there were work to do
                if leftOut.contains(trip.id) {
                    missing.append(trip.name)
                } else {
                    lines.append("\(trip.name),\(trip.distance.value),\(trip.climb.value)")
                }
                progress.update(index + 1, of: trips.count, "\(index + 1) of \(trips.count) trips")
            }
            let file = FileManager.default.temporaryDirectory.appending(path: name)
            try Data(lines.joined(separator: "\n").utf8).write(to: file, options: .atomic)
            // A file made for this export only, so the package may remove it.
            return .done(file: file, removingAfterwards: true, missing: missing)
        }

        /// A file of zeros made for this one time, written a megabyte at a time so that memory stays small: something
        /// large to share on an iPhone.
        @MainActor
        static func writeLarge(megabytes: Int, progress: ActionProgress) async throws -> ActionEnding {
            let file = FileManager.default.temporaryDirectory.appending(path: "trail-log-large.bin")
            try Data().write(to: file)
            do {
                let handle = try FileHandle(forWritingTo: file)
                defer { try? handle.close() }
                let piece = Data(count: 1_000_000)
                for written in 1 ... megabytes {
                    try Task.checkCancellation() // Stop
                    try handle.write(contentsOf: piece)
                    progress.update(written, of: megabytes, "\(written) of \(megabytes) MB")
                    await Task.yield() // so that the bar is drawn
                }
            } catch {
                try? FileManager.default.removeItem(at: file)
                throw error
            }
            return .done(file: file, removingAfterwards: true)
        }
    }
#endif
