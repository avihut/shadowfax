import Observation

/// The trips on screen, made at the app's root and handed down through the environment.
@MainActor
@Observable
final class TripStore {
    private(set) var trips = Trip.samples

    func loadSamples() {
        trips = Trip.samples
    }

    func removeAll() {
        trips = []
    }
}
