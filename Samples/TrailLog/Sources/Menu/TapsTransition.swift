// For the tap tests: what UIKit answers when the menu asks to wait for a transition. Trail Log listens in on UIKit
// itself, so the package holds nothing for it. An app that adds Shadowfax writes none of this.
#if TRAIL_LOG_MENU
    import Shadowfax
    import SwiftUI
    import UIKit

    /// `-TrailLogNotesAnswer YES` puts over the trips a button that says what UIKit has answered to each ask.
    @MainActor
    enum TapsTransition {
        static var isAsked: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNotesAnswer")
        }

        /// The menu's asks, in order.
        private static var menus: [String] = []
        /// Everybody else's, to show that the listening works where the menu asked nothing.
        private static var others = 0
        private static var isListening = false
        private static var heard: Set<OpaquePointer> = []

        static var said: String {
            let asks = menus.isEmpty ? "asked nothing" : menus.joined(separator: ", ")
            return "the menu: \(asks); others: \(others) asks\n" + TrialLog.take()
        }

        /// Each class of transition coordinator is listened to as UIKit first hands out one of it.
        static func listen() {
            guard !isListening else { return }
            isListening = true
            let selector = #selector(getter: UIViewController.transitionCoordinator)
            guard let method = class_getInstanceMethod(UIViewController.self, selector) else { return }
            typealias Original = @convention(c) (UIViewController, Selector) -> AnyObject?
            let original = unsafeBitCast(method_getImplementation(method), to: Original.self)
            let hook: @convention(block) (UIViewController) -> AnyObject? = { controller in
                let coordinator = original(controller, selector)
                if let coordinator, let kind = object_getClass(coordinator) {
                    listen(to: kind)
                }
                return coordinator
            }
            method_setImplementation(method, imp_implementationWithBlock(hook))
        }

        private static func listen(to kind: AnyClass) {
            // The same call as the menu's: `animate(alongsideTransition:completion:)`.
            let selector = NSSelectorFromString("animateAlongsideTransition:completion:")
            guard let method = class_getInstanceMethod(kind, selector), heard.insert(method).inserted else { return }
            typealias Original = @convention(c) (AnyObject, Selector, AnyObject?, AnyObject?) -> Bool
            let original = unsafeBitCast(method_getImplementation(method), to: Original.self)
            let hook: @convention(block) (AnyObject, AnyObject?, AnyObject?) -> Bool = { coordinator, during, after in
                let isQueued = original(coordinator, selector, during, after)
                // A debug build's symbols name the menu's window in what calls from it.
                if Thread.callStackSymbols.prefix(8).contains(where: { $0.contains("MenuWindow") }) {
                    menus.append(isQueued ? "queued" : "not queued")
                } else {
                    others += 1
                }
                return isQueued
            }
            method_setImplementation(method, imp_implementationWithBlock(hook))
        }
    }

    struct TapsAnswer: View {
        @State private var said = "not read"

        var body: some View {
            Button {
                said = TapsTransition.said
            } label: {
                Text(verbatim: "Answer")
            }
            .accessibilityLabel(Text(verbatim: said))
            .accessibilityIdentifier("trips.answer")
            .onAppear { TapsTransition.listen() }
        }
    }
#endif
