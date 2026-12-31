// For one tap test: what the menu's window says of the app behind it while a question is up, since the test finds a
// trip there. Behind `-TrailLogUnder YES`. It only reads, but for one thing: to count how often iOS asks the window
// `accessibilityViewIsModal`, it stands in front of that one method of the window's class.
#if TRAIL_LOG_MENU
    import SwiftUI
    import UIKit

    /// Shows what was seen, once the test asks: nothing of the app's changes while a question is up.
    struct TapsUnderButton: View {
        @State private var report = "not asked"

        var body: some View {
            Button {
                report = TapsUnder.report()
            } label: {
                Text(verbatim: "Under")
            }
            .accessibilityLabel(Text(verbatim: report))
            .buttonStyle(.glass)
            .padding()
            .accessibilityIdentifier("trips.under")
        }
    }

    @MainActor
    enum TapsUnder {
        static var isAsked: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogUnder")
        }

        private struct Question {
            let first: String
            var last: String
            var asked = 0
            var saidModal = 0
        }

        private typealias Getter = @convention(c) (AnyObject, Selector) -> Bool

        private static var questions: [Question] = []
        private static var isUp = false
        private static var askedWithNone = 0
        /// The window's own answer, asked here without being counted.
        private static var isModal: ((UIView) -> Bool)?

        static func start() {
            let timer = Timer(timeInterval: 0.2, repeats: true) { _ in
                MainActor.assumeIsolated { look() }
            }
            RunLoop.main.add(timer, forMode: .common)
        }

        static func report() -> String {
            let each = questions.enumerated().map { index, one in
                "question \(index + 1): asked \(one.asked) times, answered modal \(one.saidModal) times\n"
                    + "first seen: \(one.first)\nlast seen: \(one.last)"
            }
            return (["asked \(askedWithNone) times with no question up"] + each).joined(separator: "\n")
        }

        private static var windows: [UIWindow] {
            UIApplication.shared.connectedScenes.flatMap { ($0 as? UIWindowScene)?.windows ?? [] }
        }

        private static var menuWindow: UIWindow? {
            windows.first { "\(type(of: $0))" == "MenuWindow" }
        }

        private static func look() {
            guard let window = menuWindow else {
                isUp = false
                return
            }
            stand(before: window)
            update(window)
        }

        /// Opens an entry for a question that has come, and keeps its last sight while it is up.
        private static func update(_ window: UIWindow) {
            // An alert anywhere, or anything the menu's sheet presents: a question, however it is made.
            let sheet = window.rootViewController?.presentedViewController
            guard sheet.flatMap(presented) != nil || windows.contains(where: { hasAlert($0.rootViewController) }) else {
                isUp = false
                return
            }
            let now = facts(window)
            if isUp {
                questions[questions.count - 1].last = now
            } else {
                isUp = true
                questions.append(Question(first: now, last: now))
            }
        }

        private static func stand(before window: UIWindow) {
            guard isModal == nil else { return }
            let selector = NSSelectorFromString("accessibilityViewIsModal") // the getter's name
            guard let method = class_getInstanceMethod(type(of: window), selector) else { return }
            let original = unsafeBitCast(method_getImplementation(method), to: Getter.self)
            isModal = { original($0, selector) }
            let counting: @convention(block) (UIView) -> Bool = { view in
                let answer = original(view, selector)
                guard Thread.isMainThread else { return answer }
                MainActor.assumeIsolated {
                    if let window = view as? UIWindow {
                        update(window)
                    }
                    if isUp {
                        questions[questions.count - 1].asked += 1
                        questions[questions.count - 1].saidModal += answer ? 1 : 0
                    } else {
                        askedWithNone += 1
                    }
                }
                return answer
            }
            method_setImplementation(method, imp_implementationWithBlock(counting))
        }

        private static func hasAlert(_ controller: UIViewController?) -> Bool {
            guard let controller else { return false }
            return controller is UIAlertController || controller.children.contains { hasAlert($0) }
                || hasAlert(presented(by: controller))
        }

        /// What this one presents itself: `presentedViewController` answers for its ancestors' too.
        private static func presented(by controller: UIViewController) -> UIViewController? {
            controller.presentedViewController.flatMap { $0.presentingViewController === controller ? $0 : nil }
        }

        private static func chain(_ controller: UIViewController) -> String {
            var text = String("\(type(of: controller))".prefix(60))
            if controller is UIAlertController {
                text += " (style \(controller.modalPresentationStyle.rawValue))"
            }
            let held = controller.children.map(chain).filter { $0.contains(" presents ") }
            if !held.isEmpty {
                text += " [holds \(held.joined(separator: ", "))]"
            }
            if let next = presented(by: controller) {
                text += " presents \(chain(next))"
            }
            return text
        }

        /// The views under `view` that hide others from VoiceOver, or themselves.
        private static func hiding(_ view: UIView, depth: Int) -> [String] {
            view.subviews.flatMap { sub in
                let says = [
                    sub.accessibilityViewIsModal ? "modal" : nil,
                    sub.accessibilityElementsHidden ? "hidden" : nil,
                ].compactMap(\.self)
                let own = says
                    .isEmpty ? [] : ["\(depth) \("\(type(of: sub))".prefix(60)) \(says.joined(separator: " "))"]
                return own + hiding(sub, depth: depth + 1)
            }
        }

        private static func facts(_ window: UIWindow) -> String {
            let modal = isModal?(window)
            let sheet = window.rootViewController?.presentedViewController?.presentationController
                as? UISheetPresentationController
            var lines = [
                "modal \(modal.map(String.init) ?? "unread"), so reaches the app \(modal.map { "\(!$0)" } ?? "unread")",
                "detent \(sheet?.selectedDetentIdentifier?.rawValue ?? "nil"), live up through "
                    + (sheet?.largestUndimmedDetentIdentifier?.rawValue ?? "nil"),
            ]
            for one in windows {
                let chain = one.rootViewController.map(chain) ?? "no root"
                lines.append("\(type(of: one)) level \(one.windowLevel.rawValue) key \(one.isKeyWindow) "
                    + "hidden \(one.isHidden): \(chain); hiding: \(hiding(one, depth: 1).joined(separator: ", "))")
            }
            return lines.joined(separator: "\n")
        }
    }
#endif
