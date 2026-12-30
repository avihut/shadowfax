// What the tap tests ask for by a launch argument, to try the menu where Trail Log itself wouldn't take it. An
// app that adds Shadowfax writes none of this.
#if TRAIL_LOG_MENU
    import SwiftUI

    /// `-TrailLogOver sheet|cover|alert` puts that over the trips at launch. `-TrailLogNoShake YES` and
    /// `-TrailLogNoRows YES` leave the shake or the rows out of the menu.
    struct TapsSetup: ViewModifier {
        static var hasNoShake: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNoShake")
        }

        static var hasNoRows: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNoRows")
        }

        private let over = UserDefaults.standard.string(forKey: "TrailLogOver")
        @State private var isSheet = false
        @State private var isCover = false
        @State private var isAlert = false

        func body(content: Content) -> some View {
            content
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
#endif
