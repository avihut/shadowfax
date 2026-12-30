import SwiftUI

struct TripsView: View {
    @Environment(TripStore.self) private var store

    var body: some View {
        NavigationStack {
            List(store.trips) { trip in
                NavigationLink(value: trip) {
                    LabeledContent {
                        Text(trip.distance, format: .measurement(width: .abbreviated, usage: .road))
                    } label: {
                        Text(trip.name)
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
    }
}
