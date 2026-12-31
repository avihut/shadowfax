#if canImport(UIKit)
    import UIKit
#endif

/// Opens the menu when the phone is shaken.
///
/// The app's own handling of a shake goes on working. An app that lists no `Shake()` gets no hook at all.
public struct Shake: DebugExtension {
    /// Makes the trigger. It does nothing until the menu is attached.
    public init() {}

    /// Starts listening for the system's shake.
    public func attach(to menu: Shadowfax) {
        #if canImport(UIKit)
            ShakeHook.add { [weak menu] in
                menu?.open()
                return menu != nil
            }
        #endif
    }
}

#if canImport(UIKit)
    /// The one change the package makes to the system: after `UIWindow` has handled a shake, its listeners hear of
    /// it. It goes in when the first listener is added, so linking the package changes nothing.
    @MainActor
    enum ShakeHook {
        /// Each answers false once its menu is gone, and is dropped then.
        private static var listeners: [() -> Bool] = []
        private static var isInstalled = false

        static func add(_ listener: @escaping () -> Bool) {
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
                listeners = listeners.filter { $0() }
            }
            let implementation = imp_implementationWithBlock(hook)
            // `UIWindow` inherits this method. Adding it there leaves every other responder's as it was.
            if !class_addMethod(UIWindow.self, selector, implementation, method_getTypeEncoding(method)) {
                method_setImplementation(method, implementation)
            }
        }
    }
#endif
