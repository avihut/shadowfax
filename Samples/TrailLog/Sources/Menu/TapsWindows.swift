// TRIAL on iOS 26.0, never merged: the app's windows as the app itself has them, written down when a test asks, to tell
// which one a second window is. Only where the test names the file.
#if TRAIL_LOG_MENU
    import notify
    import UIKit

    @MainActor
    enum TapsWindows {
        static func listen() {
            guard let path = ProcessInfo.processInfo.environment["TRAIL_LOG_WINDOWS"] else { return }
            var token: Int32 = 0
            notify_register_dispatch("TrailLog.sayWindows", &token, .main) { _ in
                MainActor.assumeIsolated { write(to: path) }
            }
        }

        /// The first line counts the package's windows, told by their class: `Shadowfax.` is its module, and the menu's
        /// window is the only one it makes. Then every window each scene lists, hidden ones too.
        private static func write(to path: String) {
            let scenes = Array(UIApplication.shared.connectedScenes)
            let every = scenes.flatMap { ($0 as? UIWindowScene)?.windows ?? [] }
            let ours = every.filter { String(reflecting: type(of: $0)).hasPrefix("Shadowfax.") }
            var lines = ["windows of ours: \(ours.count), shown: \(ours.count(where: { !$0.isHidden }))"]
            for (number, scene) in scenes.enumerated() {
                let windows = (scene as? UIWindowScene)?.windows ?? []
                lines.append("scene \(number): \(type(of: scene)), state \(scene.activationState.rawValue)")
                lines.append(" it lists \(windows.count):")
                lines += windows.map { "  " + said($0) }
            }
            try? lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
        }

        private static func said(_ window: UIWindow) -> String {
            let root = window.rootViewController.map { String(reflecting: type(of: $0)) } ?? "none"
            let kind = "\(String(reflecting: type(of: window))), level \(window.windowLevel.rawValue)"
            return "\(kind), hidden \(window.isHidden)"
                + ", key \(window.isKeyWindow), alpha \(window.alpha), frame \(window.frame), root \(root)"
        }
    }
#endif
