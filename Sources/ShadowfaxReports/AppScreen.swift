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

        /// The app's windows as they are drawn now, the package's own left out. Nil with no scene or no window.
        static func picture() -> Picture? {
            guard let scene else { return nil }
            let windows = scene.windows
                // The package's windows are told by their module's name, the core's being out of reach from here.
                .filter { !$0.isHidden && !String(reflecting: type(of: $0)).hasPrefix("Shadowfax") }
                .sorted { $0.windowLevel < $1.windowLevel }
            guard !windows.isEmpty else { return nil }
            let image = UIGraphicsImageRenderer(bounds: scene.screen.bounds).image { _ in
                for window in windows {
                    window.drawHierarchy(in: window.frame, afterScreenUpdates: false)
                }
            }
            return { image.pngData() }
        }
    }
#endif
