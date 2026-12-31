import SwiftUI

/// What the app knows of its own screens, and how it starts them over.
@MainActor
@Observable
final class TrailScreens {
    static let shared = TrailScreens()

    /// Changing it makes the screens anew, from the first one.
    private(set) var generation = 0
    /// A trip's page is on screen. A shake belongs to the app there.
    @ObservationIgnored var isTripOpen = false

    func startOver() {
        generation += 1
    }
}

extension EnvironmentValues {
    /// Whether each trip in the list has a flag beside its name.
    @Entry var showsTripMarkers = false
}

struct TripsView: View {
    @Environment(TripStore.self) private var store
    @Environment(\.showsTripMarkers) private var showsMarkers

    var body: some View {
        NavigationStack {
            List(store.trips) { trip in
                NavigationLink(value: trip) {
                    LabeledContent {
                        Text(trip.distance, format: .measurement(width: .abbreviated, usage: .road))
                    } label: {
                        HStack {
                            if showsMarkers {
                                Image(systemName: "flag")
                                    .accessibilityLabel("Flagged")
                            }
                            Text(trip.name)
                        }
                        Text(trip.date, format: .dateTime.day().month().year())
                    }
                }
                .accessibilityIdentifier("trips.row.\(trip.id)")
            }
            .overlay {
                if store.trips.isEmpty {
                    ContentUnavailableView("No trips", systemImage: "map")
                }
            }
            .navigationTitle("Trips")
            .navigationDestination(for: Trip.self) { TripView(trip: $0) }
        }
    }
}

struct TripView: View {
    let trip: Trip
    @State private var isNoting = false

    var body: some View {
        List {
            LabeledContent("Date") {
                Text(trip.date, format: .dateTime.day().month().year())
            }
            LabeledContent("Distance") {
                Text(trip.distance, format: .measurement(width: .abbreviated, usage: .road))
            }
            LabeledContent("Climb") {
                Text(trip.climb, format: .measurement(width: .abbreviated, usage: .asProvided))
            }
            Section("Notes") {
                Text(trip.notes)
            }
        }
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Note", systemImage: "square.and.pencil") { isNoting = true }
                .accessibilityIdentifier("trip.note")
        }
        .sheet(isPresented: $isNoting) {
            NavigationStack {
                Text(trip.notes)
                    .padding()
                    .toolbar {
                        Button("Done") { isNoting = false }
                            .accessibilityIdentifier("note.done")
                    }
            }
        }
        .onAppear { TrailScreens.shared.isTripOpen = true }
        .onDisappear { TrailScreens.shared.isTripOpen = false }
    }
}
