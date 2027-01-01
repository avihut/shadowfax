// What the taps of V1.7's mends press and read, by `-TrailLogMends YES`, and the size of the large file. An app
// that adds Shadowfax writes none of this.
#if TRAIL_LOG_MENU
    import Shadowfax
    import SwiftUI

    extension TapsSetup {
        static var hasMends: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogMends")
        }

        /// `-TrailLogLargeFile 2` makes the large file of "Trail tools" that many megabytes, not 300.
        static var largeFileMegabytes: Int {
            let megabytes = UserDefaults.standard.integer(forKey: "TrailLogLargeFile")
            return megabytes > 0 ? megabytes : 300
        }
    }

    /// Says, over the trips, whether the question of `menu.inner` was up when the menu had closed.
    struct TapsInnerAnswer: View {
        var body: some View {
            Text(verbatim: "Inner")
                .accessibilityLabel(Text(verbatim: TapsInner.shared.closed))
                .padding()
                .accessibilityIdentifier("trips.inner")
        }
    }

    @Observable
    @MainActor
    private final class TapsInner {
        static let shared = TapsInner()
        var closed = "not closed"
    }

    /// What the taps of V1.7's mends press: `.copies(_:)` on a button and on a link, an action whose file is not
    /// there, one that is over at once, and a controller in the sheet that puts up a question of its own.
    struct TapsMendRows: View {
        var body: some View {
            Button("Copy from a button") {}
                .copies("from a button")
                .accessibilityIdentifier("menu.copiesButton")
            Link("Copy from a link", destination: URL(string: "https://example.com")!)
                .copies("from a link")
                .accessibilityIdentifier("menu.copiesLink")
            ActionRow("Make a lost file", id: "menu.lose") { _ in
                try await Task.sleep(for: .seconds(6)) // time to close the menu on it
                return .done(file: URL(filePath: "/nothing-here/lost.csv"))
            }
            ActionRow("Over at once", id: "menu.atOnce", done: "Done at once") { _ in .done }
            TapsInnerRow()
                .frame(height: 44)
        }
    }

    private struct TapsInnerRow: UIViewControllerRepresentable {
        func makeUIViewController(context _: Context) -> TapsInnerController {
            TapsInnerController()
        }

        func updateUIViewController(_: TapsInnerController, context _: Context) {}
    }

    /// Puts a question up itself, and not by the sheet: the sheet's own `presentedViewController` doesn't say it.
    /// While the question is still coming up, which takes long on purpose, it asks for the menu to close.
    private final class TapsInnerController: UIViewController, UIViewControllerTransitioningDelegate,
        UIViewControllerAnimatedTransitioning {
        private var isUp = false

        override func viewDidLoad() {
            super.viewDidLoad()
            definesPresentationContext = true
            let button = UIButton(type: .system, primaryAction: UIAction(title: "Close from inside") { [weak self] _ in
                self?.askAndClose()
            })
            button.accessibilityIdentifier = "menu.inner"
            button.frame = view.bounds
            button.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(button)
        }

        private func askAndClose() {
            let question = UIViewController()
            question.modalPresentationStyle = .overCurrentContext
            question.transitioningDelegate = self
            present(question, animated: true)
            Tools.menu.close {
                TapsInner.shared.closed = self.isUp ? "after the question was up" : "before the question was up"
            }
        }

        func animationController(
            forPresented _: UIViewController, presenting _: UIViewController, source _: UIViewController,
        ) -> (any UIViewControllerAnimatedTransitioning)? {
            self
        }

        func transitionDuration(using _: (any UIViewControllerContextTransitioning)?) -> TimeInterval {
            3
        }

        func animateTransition(using context: any UIViewControllerContextTransitioning) {
            guard let question = context.view(forKey: .to) else { return context.completeTransition(false) }
            question.frame = context.containerView.bounds
            question.alpha = 0
            context.containerView.addSubview(question)
            UIView.animate(withDuration: 3) {
                question.alpha = 1
            } completion: { isFinished in
                // Not `present`'s completion, which may run too when UIKit cuts a presentation short.
                self.isUp = isFinished
                context.completeTransition(isFinished)
            }
        }
    }
#endif
