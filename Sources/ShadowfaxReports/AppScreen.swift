#if canImport(UIKit)
    import UIKit

    /// The app's screen: the scene in front, and a picture of it.
    @MainActor
    enum AppScreen {
        /// The scene in front, or, with none in front, any the app has.
        static var scene: UIWindowScene? {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let order: [UIScene.ActivationState] = [.foregroundActive, .foregroundInactive, .background]
            return order.lazy.compactMap { state in scenes.first { $0.activationState == state } }.first
        }

        /// The app's windows that are on the screen, lowest first: the package's own are not among them.
        private static func windows(of scene: UIWindowScene) -> [UIWindow] {
            scene.windows
                // The package's windows are told by their module's name, the core's being out of reach from here.
                .filter { !$0.isHidden && !String(reflecting: type(of: $0)).hasPrefix("Shadowfax") }
                .sorted { $0.windowLevel < $1.windowLevel }
        }

        /// The window of the app's that the composer stands over: the one with the keyboard, unless that is a window
        /// of the package's, such as the one that says how an action ended.
        static func front(of scene: UIWindowScene) -> UIWindow? {
            let windows = windows(of: scene)
            return windows.first(where: \.isKeyWindow)
                ?? windows.first { $0.windowLevel == .normal }
                ?? windows.first
        }

        /// The app's windows as they are drawn now. Nil with no scene or no window.
        static func picture() -> Picture? {
            guard let scene else { return nil }
            let windows = windows(of: scene)
            guard !windows.isEmpty else { return nil }
            // No transparency and eight bits a colour: left to itself the renderer takes sixteen on a wide screen,
            // twice the memory to fill while the menu waits.
            let format = UIGraphicsImageRendererFormat(for: windows[0].traitCollection)
            format.opaque = true
            format.preferredRange = .standard
            let image = UIGraphicsImageRenderer(bounds: scene.screen.bounds, format: format).image { _ in
                for window in windows {
                    window.drawHierarchy(in: window.frame, afterScreenUpdates: false)
                }
            }
            TrialWays.run(scene, windows) // TRIAL
            return { image.pngData() }
        }
    }
#endif
