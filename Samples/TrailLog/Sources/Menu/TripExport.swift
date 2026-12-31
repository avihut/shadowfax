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
    }
#endif
