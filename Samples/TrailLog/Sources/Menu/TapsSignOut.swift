// For the tap tests: Trail Log as an app whose menu is kept by a `static let` and hangs on its signed-in screens only.
#if TRAIL_LOG_MENU
    import Shadowfax
    import SwiftUI

    /// `-TrailLogSignsOut YES`: the menu is on the trips, and `Sign out` swaps them for a field to type in.
    struct TapsSignOut: ViewModifier {
        static var isAsked: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogSignsOut")
        }

        private static let menu = Shadowfax { Shake() }
        @State private var isSignedIn = true
        @State private var text = ""

        func body(content: Content) -> some View {
            if isSignedIn {
                content
                    .debugMenu(Self.menu)
                    .safeAreaInset(edge: .bottom) {
                        Button("Sign out") { isSignedIn = false }
                            .accessibilityIdentifier("signedIn.signOut")
                    }
            } else {
                TextField("Name", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .padding()
                    .accessibilityIdentifier("signedOut.field")
            }
        }
    }
#endif
