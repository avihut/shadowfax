// A second menu, as an app that had one of its own would move it over: twelve sections, opened from a button of the
// app's or by the launch argument `-openDebugMenu YES`.
#if TRAIL_LOG_MENU
    import Shadowfax
    import ShadowfaxDiagnostics
    import SwiftUI

    @MainActor
    enum Tools {
        /// A switch of the app's own that is kept, which the list of trips follows.
        static let markers = KeptSwitch("trail.markers")

        static let menu = Shadowfax(title: "Trail tools") {
            LaunchArgument() // -openDebugMenu YES
            TapsRows() // empty unless a tap test asks
            BuildInfo { ["App: Trail Log"] } // 1
            SlowAnimations() // 2
            Rows {
                MarkerSection() // 3
                TripSection() // 4
                ScreenSection() // 5
                DisplaySection() // 6
                UnitsSection() // 7
                TotalsSection() // 8
                ServerSection() // 9
                WrappedSection() // 10
                NotesSection() // 11
            }
            ResetEverything { TrailSettings.shared.reset() } // 12
        }
        // Low, with the app live behind, so that what a switch changes is seen at once.
        .sheet(heights: [.medium, .large], liveBehindLowest: true)
        // The app's own look around the whole menu, and a value its rows read.
        .around { $0.fontDesign(.rounded).environment(\.isInTrailTools, true) }
    }

    extension EnvironmentValues {
        @Entry var isInTrailTools = false
    }

    private struct MarkerSection: View {
        var body: some View {
            Section("Trips list") {
                Toggle("Flag each trip", isOn: Bindable(Tools.markers).isOn)
                    .accessibilityIdentifier("tools.markers")
            }
        }
    }

    private struct TripSection: View {
        @Environment(TripStore.self) private var store

        var body: some View {
            Section("Sample trips") {
                Button("Load them again") { store.loadSamples() }
                    .accessibilityIdentifier("tools.load")
                ActionRow(
                    "Make a large file", id: "tools.largeFile", running: "Writing the file", done: "File ready",
                ) { progress in
                    try await TripExport.writeLarge(megabytes: TapsSetup.largeFileMegabytes, progress: progress)
                }
            }
        }
    }

    /// Both close the menu before the app's screens are made anew: one from a question, one from a sheet.
    private struct ScreenSection: View {
        @State private var isShowingSheet = false
        @Bindable private var settings = TrailSettings.shared

        var body: some View {
            Section("Screens") {
                ActionRow(
                    "Start the screens over", id: "tools.startOver",
                    ask: { .init("Start the screens over?", confirm: "Start over") },
                    action: {
                        TrialLog.add("the question's action runs, and closes at once")
                        Tools.menu.close { TrailScreens.shared.startOver() }
                    },
                )
                // TRIAL: the same, a tenth of a second after the action began.
                ActionRow(
                    "Start over a moment later", id: "tools.startOverLater",
                    ask: { .init("Start the screens over?", confirm: "Start over") },
                    action: {
                        TrialLog.add("the question's action runs, and closes in a tenth of a second")
                        try await Task.sleep(for: .milliseconds(100))
                        Tools.menu.close { TrailScreens.shared.startOver() }
                    },
                )
                Button("Start over from a sheet") { isShowingSheet = true }
                    .accessibilityIdentifier("tools.sheet")
                    .sheet(isPresented: $isShowingSheet) {
                        StartOverSheet()
                    }
                Toggle("Show a text field", isOn: $settings.showsField)
                    .accessibilityIdentifier("tools.textField")
            }
        }
    }

    private struct StartOverSheet: View {
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            VStack(spacing: 20) {
                Button("Close and start over") {
                    TrialLog.add("the sheet's button was pressed, and closes at once")
                    dismiss()
                    Tools.menu.close { TrailScreens.shared.startOver() }
                }
                .accessibilityIdentifier("sheet.startOver")
                // TRIAL: the same, a tenth of a second after the press.
                Button("Close and start over a moment later") {
                    TrialLog.add("the sheet's button was pressed, and closes in a tenth of a second")
                    dismiss()
                    Task {
                        try? await Task.sleep(for: .milliseconds(100))
                        Tools.menu.close { TrailScreens.shared.startOver() }
                    }
                }
                .accessibilityIdentifier("sheet.startOverLater")
            }
        }
    }

    private struct DisplaySection: View {
        @Bindable var settings = TrailSettings.shared

        var body: some View {
            Section("Display") {
                SliderRow("Zoom", value: $settings.zoom, in: 1 ... 4, step: 0.5, id: "tools.zoom") {
                    $0.formatted(.number.precision(.fractionLength(1)))
                }
            }
        }
    }

    private struct UnitsSection: View {
        @Bindable var settings = TrailSettings.shared

        var body: some View {
            Section("Units") {
                Picker("Distance", selection: $settings.usesMiles) {
                    Text("Kilometres").tag(false)
                    Text("Miles").tag(true)
                }
                .accessibilityIdentifier("tools.units")
            }
        }
    }

    private struct TotalsSection: View {
        @Environment(TripStore.self) private var store

        var body: some View {
            Section("Totals") {
                NavigationLink("Count the trips") {
                    List {
                        LabeledContent("Trips", value: store.trips.count, format: .number)
                    }
                    .navigationTitle("Totals")
                }
                .accessibilityIdentifier("tools.totals")
            }
        }
    }

    private struct ServerSection: View {
        var body: some View {
            Section("Server") {
                LabeledContent("Address", value: "staging.example.com")
                    .copies("staging.example.com")
                    .accessibilityIdentifier("tools.server")
            }
        }
    }

    /// Shows that what the app put around the menu reaches its rows.
    private struct WrappedSection: View {
        @Environment(\.isInTrailTools) private var isInTools

        var body: some View {
            Section("Look") {
                LabeledContent("The app’s own look", value: String(localized: isInTools ? "On" : "Off"))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("tools.wrapped")
            }
        }
    }

    private struct NotesSection: View {
        var body: some View {
            Section {
                Text("These rows are Trail Log’s own.")
                    .accessibilityIdentifier("tools.note")
            } header: {
                Text("Notes")
            } footer: {
                Text("Nothing here leaves the phone.")
            }
        }
    }
#endif
