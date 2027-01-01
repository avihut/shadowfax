// For the tap tests: what the menu's window answers to `accessibilityViewIsModal`, and every window by its class. A
// test asks by a notification and reads a file, since a control of the app's would lie behind the menu. Only where the
// test names the file.
#if TRAIL_LOG_MENU
    import notify
    import UIKit

    @MainActor
    enum TapsModal {
        static func listen() {
            guard let path = ProcessInfo.processInfo.environment["TRAIL_LOG_MODAL"] else { return }
            var token: Int32 = 0
            notify_register_dispatch("TrailLog.sayModal", &token, .main) { _ in
                MainActor.assumeIsolated { write(modal(), to: path) }
            }
            notify_register_dispatch("TrailLog.sayWindows", &token, .main) { _ in
                MainActor.assumeIsolated { write(classes(), to: path) }
            }
        }

        private static var windows: [UIWindow] {
            UIApplication.shared.connectedScenes.flatMap { ($0 as? UIWindowScene)?.windows ?? [] }
        }

        private static func modal() -> String {
            let menu = windows.first { "\(type(of: $0))" == "MenuWindow" }
            return menu.map { $0.accessibilityViewIsModal ? "yes" : "no" } ?? "no menu"
        }

        /// A line a window: its class with the module that declares it, such as `Shadowfax.MenuWindow`.
        private static func classes() -> String {
            windows.map { String(reflecting: type(of: $0)) + ($0.isHidden ? " (hidden)" : "") }
                .joined(separator: "\n")
        }

        private static func write(_ answer: String, to path: String) {
            try? answer.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }
#endif
