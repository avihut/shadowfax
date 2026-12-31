#if canImport(UIKit)
    import UIKit
#endif

/// Opens the menu when the phone is shaken.
///
/// The app's own handling of a shake goes on working. An app that lists no `Shake()` gets no hook at all.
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
    /// this
    /// way.
    ///
    /// - Parameter isHeldOff: Asked at each shake, and at no other time.
    public init(unless isHeldOff: @escaping @MainActor () -> Bool = { false }) {
        self.isHeldOff = isHeldOff
    }

    /// Starts listening for the system's shake.
    public func attach(to menu: Shadowfax) {
        #if canImport(UIKit)
            ShakeHook.add { [weak menu, isHeldOff] window in
                guard let menu else { return false }
                // shortcut: what lies over is anything presented over the window's root. The real thing knows which
                // view the screen is, and looks at what lies over that.
                if !isHeldOff() || window.rootViewController?.presentedViewController != nil {
                    menu.open()
                }
                return true
            }
        #endif
    }
}

#if canImport(UIKit)
    /// The one change the package makes to the system: after `UIWindow` has handled a shake, its listeners hear of
    /// it. It goes in when the first listener is added, so linking the package changes nothing.
    @MainActor
    enum ShakeHook {
        /// Each is handed the window that was shaken. It answers false once its menu is gone, and is dropped then.
        private static var listeners: [(UIWindow) -> Bool] = []
        private static var isInstalled = false

        static func add(_ listener: @escaping (UIWindow) -> Bool) {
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
                original(window, selector, motion, event)
                guard motion == .motionShake else { return }
                listeners = listeners.filter { $0(window) }
            }
            let implementation = imp_implementationWithBlock(hook)
            // `UIWindow` inherits this method. Adding it there leaves every other responder's as it was.
            if !class_addMethod(UIWindow.self, selector, implementation, method_getTypeEncoding(method)) {
                method_setImplementation(method, implementation)
            }
        }
    }
#endif
