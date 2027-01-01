// Trail Log's own rows: one of each that the package has, and of SwiftUI's that need nothing from it.
#if TRAIL_LOG_MENU
    import Shadowfax
    import SwiftUI

    /// What the menu changes, as an app's own settings would hold it.
    @Observable
    @MainActor
    final class TrailSettings {
        static let shared = TrailSettings()

        var opensLow = false
        var drawsRoute = true
        var style = RouteStyle.line
        var tilt = 12.0
        var lineWidth = 1.5
        var opacity = 0.8
        var zoom = 2.0
        var usesMiles = false
        /// The text field of the tap tests, over the trips: for a try of the menu and the keyboard on an iPhone.
        var showsField = false

        /// What a full reset puts back: the app's own part of it.
        func reset() {
            opensLow = false
            drawsRoute = true
            style = .line
            tilt = 12
            lineWidth = 1.5
            opacity = 0.8
            zoom = 2
            usesMiles = false
            showsField = false
        }
    }

    enum RouteStyle: String, CaseIterable {
        case line = "Line"
        case dots = "Dots"
    }

    /// The rows over the store's trips: the loose ones first, and then the one that destroys something, apart.
    struct TripActions: View {
        let store: TripStore
        @Bindable var settings = TrailSettings.shared

        var body: some View {
            // One trip has no track, on purpose: done, with a list of what is missing. With no trips at all, the
            // menu closes and the samples come back.
            ActionRow(
                "Export tracks", id: "menu.exportTracks",
                running: "Exporting tracks", done: "Tracks ready", failed: "Couldn’t export tracks",
                onError: { error in
                    error is NoTrips
                        ? ActionFailure(
                            "There was nothing to export. The sample trips are back.",
                            closesMenu: true, then: { store.loadSamples() },
                        )
                        : nil
                },
                action: { progress in
                    try await TripExport.write(
                        store.trips, to: "trail-log-tracks.csv", leftOut: [3], progress: progress,
                    )
                },
            )
            ActionRow(
                "Export trips", id: "menu.export",
                running: "Exporting trips", done: "Export ready", failed: "Couldn’t export",
            ) { progress in
                try await TripExport.write(store.trips, to: "trail-log-trips.csv", progress: progress)
            }
            NavigationLink {
                TripTotals(store: store)
            } label: {
                LabeledContent {} label: {
                    Text("Trip totals")
                    Text("\(store.trips.count) trips")
                }
            }
            .accessibilityIdentifier("menu.tripTotals")
        }
    }

    /// Asks in words that say what is true when the row is pressed.
    struct StartOverRow: View {
        let store: TripStore

        var body: some View {
            ActionRow(
                "Start over", id: "menu.startOver", role: .destructive,
                ask: { .init("Replace \(store.trips.count) trips with the samples?", confirm: "Replace") },
                action: {
                    store.removeAll()
                    store.loadSamples()
                },
            )
        }
    }

    /// Sections with a heading and a note, and the rows that follow what the others do.
    struct MapSections: View {
        let store: TripStore
        @Bindable var settings = TrailSettings.shared

        var body: some View {
            Section {
                Toggle("Draw the route", isOn: $settings.drawsRoute)
                    .accessibilityIdentifier("menu.drawRoute")
                Group {
                    SliderRow("Tilt", value: $settings.tilt, in: 0 ... 45, step: 1, id: "menu.tilt") {
                        "\(Int($0))°"
                    }
                    SliderRow(
                        "Line width", value: $settings.lineWidth, in: 0.5 ... 3, step: 0.25, id: "menu.lineWidth",
                    ) {
                        $0.formatted(.number.precision(.fractionLength(2)))
                    }
                    SliderRow("Opacity", value: $settings.opacity, in: 0 ... 1, step: 0.05, id: "menu.opacity") {
                        $0.formatted(.percent.precision(.fractionLength(0)))
                    }
                }
                .disabled(!settings.drawsRoute)
            } header: {
                Text("The map")
            } footer: {
                Text(settings.drawsRoute
                    ? "The route is drawn. Style: \(settings.style.rawValue)."
                    : "The route is not drawn.")
                    .accessibilityIdentifier("menu.mapNote")
            }

            // A picker with one choice marked is SwiftUI's own.
            Section {
                Picker("Style", selection: $settings.style) {
                    ForEach(RouteStyle.allCases, id: \.self) { style in
                        Text(style.rawValue)
                            .accessibilityIdentifier("menu.style.\(style)")
                    }
                }
                .pickerStyle(.inline)
                .disabled(!settings.drawsRoute)
            }

            Section("This menu") {
                Toggle(isOn: $settings.opensLow) {
                    Text("Low menu")
                    Text("From its next opening, with the app live behind")
                }
                .accessibilityIdentifier("menu.low")
                Button {
                    store.loadSamples()
                } label: {
                    // Not a LabeledContent: its two lines lose a button's tint, and the pale look when off.
                    VStack(alignment: .leading) {
                        Text("Bring back removed trips")
                        Text(store.trips.isEmpty ? "Puts the samples back" : "No trip was removed")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                    }
                }
                .disabled(!store.trips.isEmpty)
                .accessibilityIdentifier("menu.bringBack")
            }

            Section("Build") {
                LabeledContent("Version", value: Self.version)
                    .copies(Self.version)
                    .accessibilityIdentifier("menu.version")
            }
        }

        private static let version = {
            let info = Bundle.main.infoDictionary ?? [:]
            return "\(info["CFBundleShortVersionString"] ?? "?") (\(info["CFBundleVersion"] ?? "?"))"
        }()
    }

    /// A screen of the app's own, opened from a row.
    private struct TripTotals: View {
        let store: TripStore

        var body: some View {
            List {
                LabeledContent("Trips", value: store.trips.count, format: .number)
                LabeledContent("Distance") {
                    Text(
                        store.trips.reduce(Measurement(value: 0, unit: UnitLength.kilometers)) { $0 + $1.distance },
                        format: .measurement(width: .abbreviated, usage: .road),
                    )
                }
                .accessibilityIdentifier("totals.distance")
            }
            .navigationTitle("Trip totals")
        }
    }
#endif
