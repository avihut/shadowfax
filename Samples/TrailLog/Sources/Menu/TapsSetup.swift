// What the tap tests ask for by a launch argument, to try the menu where Trail Log itself wouldn't take it. An
// app that adds Shadowfax writes none of this.
#if TRAIL_LOG_MENU
    import SwiftUI

    /// `-TrailLogOver sheet|cover|alert` puts that over the trips at launch. `-TrailLogNoShake YES` and
    /// `-TrailLogNoRows YES` leave the shake or the rows out of the menu. `-TrailLogField YES` puts a text field
    /// over the trips, `-TrailLogData YES` gives the app a SwiftData store and the menu a row that uses it, and
    /// `-TrailLogLeft YES` counts what a closed menu leaves in memory.
    struct TapsSetup: ViewModifier {
        static var hasNoShake: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNoShake")
        }

        static var hasNoRows: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNoRows")
        }

        static var hasData: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogData")
        }

        static var countsLeftovers: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogLeft")
        }

        static var canTurnDark: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogCanTurnDark")
        }

        private let hasField = UserDefaults.standard.bool(forKey: "TrailLogField")
        private let over = UserDefaults.standard.string(forKey: "TrailLogOver")
        @State private var isSheet = false
        @State private var isCover = false
        @State private var isAlert = false
        @State private var text = ""
        @State private var left = -1

        func body(content: Content) -> some View {
            withStore(content)
                // The app's own light or dark, which `menu.turnDark` changes while the menu is up.
                .preferredColorScheme(TapsScheme.shared.isDark ? .dark : nil)
                .overlay(alignment: .bottomLeading) { corner }
                .onAppear {
                    isSheet = over == "sheet"
                    isCover = over == "cover"
                    isAlert = over == "alert"
                }
                .sheet(isPresented: $isSheet) {
                    under("A sheet") { isSheet = false }
                }
                .fullScreenCover(isPresented: $isCover) {
                    under("A cover") { isCover = false }
                }
                .alert("An alert", isPresented: $isAlert) {
                    Button("OK") {}
                }
        }

        /// The store is set outside `.debugMenu`, as an app sets its own, so the menu's rows reach it.
        @ViewBuilder
        private func withStore(_ content: Content) -> some View {
            if Self.hasData {
                content.modelContainer(for: TapsNote.self, inMemory: true)
            } else {
                content
            }
        }

        @ViewBuilder
        private var corner: some View {
            if hasField {
                TextField("Note", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                    .padding()
                    .accessibilityIdentifier("trips.field")
            }
            if Self.countsLeftovers {
                Button("Left: \(left)") { left = TapsLeftovers.count }
                    .buttonStyle(.glass)
                    .padding()
                    .accessibilityIdentifier("trips.countLeft")
            }
        }

        private func under(_ title: LocalizedStringKey, done: @escaping () -> Void) -> some View {
            NavigationStack {
                Text(title)
                    .toolbar {
                        Button("Done", action: done)
                            .accessibilityIdentifier("over.done")
                    }
            }
        }
    }

    /// What the app has chosen for itself, as an app's own settings would hold it.
    @Observable
    @MainActor
    final class TapsScheme {
        static let shared = TapsScheme()
        var isDark = false
    }
#endif
