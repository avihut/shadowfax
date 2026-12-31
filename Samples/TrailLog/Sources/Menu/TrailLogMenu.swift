// Everything of Trail Log's that uses Shadowfax is in this folder, and each file is whole behind the app's own
// flag, which only the test builds set (project.yml).
#if TRAIL_LOG_MENU
    import Shadowfax
    import SwiftUI

    extension View {
        /// Attaches Trail Log's debug menu to the root view. The app writes `.environment(store)` **after** this, so
        /// that the menu's rows see the store.
        func trailLogMenu(_ store: TripStore) -> some View {
            modifier(TrailLogMenu(store: store))
        }
    }

    /// The menu is built here, at the root, with the store in hand.
    private struct TrailLogMenu: ViewModifier {
        let store: TripStore
        @State private var menu: Shadowfax

        init(store: TripStore) {
            self.store = store
            _menu = State(initialValue: Shadowfax {
                if !TapsSetup.hasNoShake {
                    Shake() // how it opens
                }
                if !TapsSetup.hasNoRows {
                    Rows { // what it shows: any SwiftUI rows
                        LoadTripsRow()
                        Section {
                            RemoveTripsRow(store: store)
                        }
                    }
                }
                TapsRows() // the app's own extension, empty unless a tap test asks
            })
        }

        func body(content: Content) -> some View {
            attached(content)
                // What the rows read is set after `.debugMenu`. A change to it reaches an open menu.
                .environment(\.tripCount, store.trips.count)
                // A button of the app's own, to open the menu from code.
                .overlay(alignment: .bottomTrailing) {
                    Button("Debug menu", systemImage: "ladybug") { menu.open() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .controlSize(.large)
                        .padding()
                        .accessibilityIdentifier("trips.openMenu")
                }
                .modifier(TapsSetup())
        }

        @ViewBuilder
        private func attached(_ content: Content) -> some View {
            if TapsSetup.hasNoMenu {
                content // for the tap test that needs a measure of the app without the package
            } else {
                content.debugMenu(menu)
            }
        }
    }

    /// A row that reads the store from the environment, as any view of the app's does.
    private struct LoadTripsRow: View {
        @Environment(TripStore.self) private var store

        var body: some View {
            Button("Load sample trips") { store.loadSamples() }
                .accessibilityIdentifier("menu.loadSampleTrips")
        }
    }

    /// A row that was handed the store, and asks before it acts.
    private struct RemoveTripsRow: View {
        let store: TripStore
        @Environment(\.tripCount) private var count
        @State private var isAsking = false

        var body: some View {
            Button(role: .destructive) {
                isAsking = true
            } label: {
                LabeledContent("Remove all trips", value: count, format: .number)
            }
            .accessibilityIdentifier("menu.removeAllTrips")
            .confirmationDialog("Remove all trips?", isPresented: $isAsking, titleVisibility: .visible) {
                Button("Remove", role: .destructive) { store.removeAll() }
                    .accessibilityIdentifier("menu.removeAllTrips.confirm")
            }
        }
    }

    private extension EnvironmentValues {
        @Entry var tripCount = 0
    }
#endif
