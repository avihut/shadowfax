// The design's worst case (board Menu-worst), with `-TrailLogWorst YES` in place of Trail Log's own rows: long
// names, long values and many of them. Nothing here does anything.
#if TRAIL_LOG_MENU
    import Shadowfax
    import SwiftUI

    /// What the reporting part's rows will look like, which are not there yet.
    struct WorstReportRows: DebugExtension {
        var rows: some View {
            Section {
                NavigationLink {
                    Text("Nothing here yet")
                } label: {
                    LabeledContent {} label: {
                        Text("Report an issue")
                        Text("A picture of this screen, and what you add")
                    }
                }
                NavigationLink {
                    Text("Nothing here yet")
                } label: {
                    LabeledContent("Unsent reports", value: 1284, format: .number)
                }
            }
        }
    }

    /// The app's own, under headings of its own, so the app's name is not over them.
    struct WorstOwnRows: View {
        @State private var isLapsed = true

        var body: some View {
            Section("Trail Log · staging-eu-west-2") {
                ActionRow("Benachrichtigungseinstellungen zurücksetzen", id: "menu.worst.reset") {}
                NavigationLink {
                    Text("Nothing here yet")
                } label: {
                    LabeledContent(
                        "Paramètres de confidentialité et de sécurité", value: "Activés pour tous les comptes",
                    )
                }
                Toggle("Pretend the subscription lapsed 12 days ago", isOn: $isLapsed)
                NavigationLink {
                    Text("Nothing here yet")
                } label: {
                    LabeledContent {} label: {
                        Text("Scenarios")
                        Text("Aleksandra Wiśniewska-Kowalczyk’s 3,412 trips, imported twice")
                    }
                }
            }
            Section("Build") {
                value("Branch", "feature/offline-maps-tile-cache-rewrite")
                value("Commit", "9f8e7d6c5b4a")
            }
        }

        private func value(_ title: LocalizedStringKey, _ text: String) -> some View {
            LabeledContent(title) {
                Text(text)
                    .monospaced()
            }
            .copies(text)
        }
    }
#endif
