#if canImport(UIKit)
    import Shadowfax
    import SwiftUI
    import UIKit

    /// The window the composer is shown in, above the app's sheets, covers and alerts. It is there only while the
    /// composer is, and closing it leaves the screens under it as they were.
    final class ReportWindow: UIWindow {
        /// The one that is up. It holds itself here, and nothing holds it once it has closed.
        private(set) static var current: ReportWindow?
        private weak var below: UIWindow?
        private weak var composer: Composer?

        static func open(_ menu: Shadowfax, _ request: ReportRequest) {
            // A second report asked for while the first was on its way finds it here.
            guard current == nil, let scene = AppScreen.scene else { return }
            let window = ReportWindow(windowScene: scene)
            // shortcut: where not even a folder for the report can be made, as on a full phone, nothing opens and
            // nothing says so. The real thing tells the reporter.
            guard let composer = try? Composer(
                words: request.message,
                picture: request.picture,
                attached: request.attached,
                collect: menu.reportDraft(startingWith:),
                deliver: { [weak window] report in
                    guard let window else { return false }
                    return try await window.share(report)
                },
            ) else { return }
            current = window
            window.show(composer, environment: request.environment)
        }

        private func show(_ composer: Composer, environment: EnvironmentValues?) {
            below = windowScene.flatMap(AppScreen.front)
            // shortcut: what had the keyboard doesn't get it back when the composer closes. The real thing hands it back
            // as the menu does, which has handed it back just before this where the report came from the menu.
            below?.endEditing(true)
            self.composer = composer
            windowLevel = .alert + 1
            tintColor = below?.tintColor
            accessibilityViewIsModal = true
            var environment = environment
            // What the app did to its own views, or the list to its row, is not said of the composer.
            environment?.isEnabled = true
            environment?.redactionReasons = []
            environment?.lineLimit = nil
            environment?.textCase = nil
            // shortcut: a report from the app's code has only the tint and the light or dark of the app's window: no
            // menu is up to hand over what the app set. The real thing keeps it from the view the menu is attached to.
            let light: UIUserInterfaceStyle? = environment.map { $0.colorScheme == .dark ? .dark : .light }
            overrideUserInterfaceStyle = light ?? below?.traitCollection.userInterfaceStyle ?? .unspecified
            let host = UIHostingController(
                rootView: ReportHost(composer: composer, environment: environment) { [weak self] in
                    composer.close()
                    self?.leave()
                },
            )
            host.view.backgroundColor = .clear
            rootViewController = host
            makeKeyAndVisible()
        }

        private func leave() {
            isHidden = true
            rootViewController = nil
            below?.makeKey()
            Self.current = nil
        }

        // shortcut: after an action is picked and backed out of, the sheet may go without a word. The composer then
        // says "Sending" until Stop is tapped, and a swipe down closes it, report and all. The real thing notices that
        // the sheet is gone.

        /// The system's share sheet for the archive, over the composer. True only when the system says that it was
        /// completed.
        private func share(_ report: Report) async throws -> Bool {
            guard var top = rootViewController else { return false }
            while let next = top.presentedViewController {
                top = next
            }
            let sheet = UIActivityViewController(activityItems: [report.archive], applicationActivities: nil)
            // An iPad shows it as a popover, which needs a place to point from.
            sheet.popoverPresentationController?.sourceView = top.view
            sheet.popoverPresentationController?.sourceRect = CGRect(
                x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0,
            )
            sheet.popoverPresentationController?.permittedArrowDirections = []
            let answer = Answer()
            // The composer's half sheet would keep a tap above it from closing the share sheet.
            composer?.isCovered = true
            defer { composer?.isCovered = false }
            sheet.completionWithItemsHandler = { [weak sheet] activity, completed, _, error in
                // Backing out of a chosen action leaves the sheet up: it isn't over.
                if !completed, activity != nil, sheet?.presentingViewController != nil {
                    return
                }
                answer.give(error.map { .failure($0) } ?? .success(completed))
            }
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    answer.waiting = continuation
                    top.present(sheet, animated: true)
                }
            } onCancel: {
                Task { @MainActor in answer.give(.success(false)) }
            }
        }
    }

    /// The share sheet's answer, taken once: it may say it twice.
    @MainActor
    private final class Answer {
        var waiting: CheckedContinuation<Bool, any Error>?

        func give(_ result: Result<Bool, any Error>) {
            waiting?.resume(with: result)
            waiting = nil
        }
    }
#endif
