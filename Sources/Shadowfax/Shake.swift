#if canImport(UIKit)
    import UIKit
#endif

/// Opens the menu when the phone is shaken.
///
/// The app's own handling of a shake goes on working. A shake that opens the menu doesn't also bring up the system's
/// question to undo the typing. Any other shake does, as before. An app that lists no `Shake()` gets no hook at all.
public struct Shake: DebugExtension {
    private let isHeldOff: @MainActor () -> Bool

    /// Makes the trigger. It does nothing until the menu is attached.
    ///
    /// ```swift
    /// Shake(unless: { TripMap.isOnScreen })   // where a shake belongs to the app
    /// ```
    ///
    /// The shake stands down while `isHeldOff` says so and nothing is presented over the app's root view: over a sheet,
    /// a cover or an alert it opens the menu again. So a screen that is itself a sheet or a cover can't hold it off
    /// this way.
    ///
    /// - Parameter isHeldOff: Asked at each shake, and at no other time.
    public init(unless isHeldOff: @escaping @MainActor () -> Bool = { false }) {
        self.isHeldOff = isHeldOff
    }

    /// Starts listening for the system's shake.
    public func attach(to menu: Shadowfax) {
        #if canImport(UIKit)
            ShakeHook.add { [weak menu, isHeldOff] window in
                guard let menu else { return .gone }
                // shortcut: what lies over is anything presented over the window's root. The real thing knows which
                // view the screen is, and looks at what lies over that.
                let isHeld = isHeldOff() && window.rootViewController?.presentedViewController == nil
                return !isHeld && menu.wouldOpen ? .opens { menu.open() } : .staysShut
            }
        #endif
    }
}

#if canImport(UIKit)
    /// The package's hook in the system: its listeners are asked about a shake before `UIWindow` handles it, and one
    /// that opens its menu does so after. While the system handles such a shake, its question to undo the typing is
    /// switched off. The hook goes in when the first listener is added, so linking the package changes nothing.
    @MainActor
    enum ShakeHook {
        /// What a listener says of a shake, before the system has handled it.
        enum Heard {
            /// Its menu is gone: the listener is dropped.
            case gone
            case staysShut
            case opens(() -> Void)
        }

        /// Each is handed the window that was shaken.
        private static var listeners: [(UIWindow) -> Heard] = []
        private static var isInstalled = false

        static func add(_ listener: @escaping (UIWindow) -> Heard) {
            install()
            listeners.append(listener)
        }

        private static func install() {
            guard !isInstalled else { return }
            isInstalled = true

            let selector = #selector(UIResponder.motionEnded(_:with:))
            guard let method = class_getInstanceMethod(UIWindow.self, selector) else { return }
            typealias Original = @convention(c) (UIWindow, Selector, UIEvent.EventSubtype, UIEvent?) -> Void
            let original = unsafeBitCast(method_getImplementation(method), to: Original.self)
            let hook: @convention(block) (UIWindow, UIEvent.EventSubtype, UIEvent?) -> Void = { window, motion, event in
                guard motion == .motionShake else { return original(window, selector, motion, event) }
                // Asked first, so that what a listener sees is the screen before any question of the system's is on it.
                var openings: [() -> Void] = []
                listeners = listeners.filter { listener in
                    switch listener(window) {
                    case .gone: return false
                    case .staysShut: break
                    case let .opens(open): openings.append(open)
                    }
                    return true
                }
                // A shake that opens nothing is the system's and the app's alone: the switch isn't touched for it.
                guard !openings.isEmpty else { return original(window, selector, motion, event) }
                // iOS reads this switch within its own handling of the shake, so it is off for that call alone.
                let application = UIApplication.shared
                let asksToUndo = application.applicationSupportsShakeToEdit
                application.applicationSupportsShakeToEdit = false
                original(window, selector, motion, event)
                // Put back only if it is still as we left it, as `Awake` does: an app that turned it on meanwhile, in
                // its own handling of the shake, keeps its word.
                if !application.applicationSupportsShakeToEdit {
                    application.applicationSupportsShakeToEdit = asksToUndo
                }
                for open in openings {
                    open()
                }
            }
            let implementation = imp_implementationWithBlock(hook)
            // `UIWindow` inherits this method. Adding it there leaves every other responder's as it was.
            if !class_addMethod(UIWindow.self, selector, implementation, method_getTypeEncoding(method)) {
                method_setImplementation(method, implementation)
            }
        }
    }
#endif
