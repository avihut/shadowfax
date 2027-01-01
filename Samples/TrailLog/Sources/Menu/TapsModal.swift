// For the tap tests: what the menu's window answers to `accessibilityViewIsModal`. A test asks by a notification and
// reads a file, since a control of the app's would lie behind the menu. Only where the test names the file.
#if TRAIL_LOG_MENU
    import notify
    import UIKit

    @MainActor
    enum TapsModal {
        static func listen() {
            guard let path = ProcessInfo.processInfo.environment["TRAIL_LOG_MODAL"] else { return }
            var token: Int32 = 0
            notify_register_dispatch("TrailLog.sayModal", &token, .main) { _ in
                MainActor.assumeIsolated { write(to: path) }
            }
        }

        private static func write(to path: String) {
            let windows = UIApplication.shared.connectedScenes.flatMap { ($0 as? UIWindowScene)?.windows ?? [] }
            let menu = windows.first { "\(type(of: $0))" == "MenuWindow" }
            let answer = menu.map { $0.accessibilityViewIsModal ? "yes" : "no" } ?? "no menu"
            try? answer.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }
#endif
