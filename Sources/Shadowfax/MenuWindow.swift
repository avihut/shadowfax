#if canImport(UIKit)
    import SwiftUI
    import UIKit

    /// The environment the rows are to see, as the app's tree last handed it over.
    @MainActor
    final class KeptEnvironment {
        var environment: EnvironmentValues?

        func take(_ environment: EnvironmentValues, for menu: Shadowfax) {
            self.environment = environment
            guard let window = menu.presented as? MenuWindow else { return }
            // The menu is a view tree of its own: it is told after this tree's update, not in the middle of it.
            Task { [environment] in window.follow(environment) }
        }
    }

    /// An empty view in the app's tree, which gives the menu a window to open over.
    struct MenuAnchor: UIViewRepresentable {
        let menu: Shadowfax
        let kept: KeptEnvironment

        func makeUIView(context _: Context) -> MenuAnchorView {
            MenuAnchorView()
        }

        func updateUIView(_ view: MenuAnchorView, context: Context) {
            view.menu = menu
            view.kept = kept
            // In case the menu is opened before the first hand-over.
            kept.environment = kept.environment ?? context.environment
            view.connect()
        }
    }

    final class MenuAnchorView: UIView {
        var menu: Shadowfax?
        var kept: KeptEnvironment?

        /// It is there to be in the tree, and takes no part in touches or in what VoiceOver reads.
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            accessibilityElementsHidden = true
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("MenuAnchorView is made in code")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            connect()
        }

        func connect() {
            guard window != nil, let menu else { return }
            // shortcut: an app with several scenes opens the menu in the one attached or updated last. The real
            // thing picks the scene in front.
            menu.present = { [weak self] menu in
                guard let self, let window, let environment = kept?.environment else { return nil }
                return MenuWindow(menu: menu, environment: environment, over: window)
            }
            menu.attach()
        }
    }

    /// The window the menu is shown in, above the app's sheets, covers and alerts. It exists only while the menu is
    /// up, and closing the menu leaves what was under it as it was.
    final class MenuWindow: UIWindow, MenuOnScreen {
        let model: MenuModel
        private weak var below: UIWindow?
        /// The height the app is live behind the sheet at, as it was when the menu opened. Nil where it never is.
        private let liveHeight: PresentationDetent?
        /// Takes the window off the screen and tells the menu. Nil once it has.
        private var leaving: (() -> Void)?
        private var isAskedToClose = false

        var isLeaving: Bool {
            isAskedToClose || rootViewController?.presentedViewController?.isBeingDismissed == true
        }

        /// Nil when a menu is already up here, whichever value asked for it.
        init?(menu: Shadowfax, environment: EnvironmentValues, over appWindow: UIWindow) {
            guard let scene = appWindow.windowScene,
                  !scene.windows.contains(where: { $0 is MenuWindow && !$0.isHidden })
            else { return nil }
            let lowest = menu.lowestHeight(on: appWindow.bounds.height)?.detent
            liveHeight = menu.isLiveBehind ? lowest : nil
            model = MenuModel(environment: environment, detent: lowest ?? .large)
            below = scene.keyWindow
            super.init(windowScene: scene)

            // The keyboard sits above every window level, so it goes first.
            // shortcut: it does not come back when the menu closes. The real thing restores the field's focus.
            below?.endEditing(true)
            windowLevel = .alert + 1
            tintColor = appWindow.tintColor
            follow(environment)
            leaving = { [weak self, weak menu] in
                self?.isHidden = true
                self?.rootViewController = nil
                self?.below?.makeKey()
                menu?.closed()
            }
            let host = UIHostingController(rootView: MenuHost(
                menu: menu,
                model: model,
                heights: menu.detents, // as they are at this opening
                liveHeight: liveHeight,
            ) { [weak self] in
                self?.leave()
            })
            host.view.backgroundColor = .clear
            rootViewController = host
            makeKeyAndVisible()
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("MenuWindow is made in code")
        }

        /// The app behind is to take touches and be there for VoiceOver only while the sheet rests at the height it is
        /// live behind, with no question or sheet of a row's over it.
        private var reachesApp: Bool {
            model.detent == liveHeight && rootViewController?.presentedViewController?.putUp.isEmpty != false
        }

        /// Modal wherever the app can't be reached: the menu tells iOS that it alone is to be read. It is asked for
        /// each time, since the height and what is over the sheet change while the menu is up. The answer was seen to
        /// be right at each step; what VoiceOver does with it was not tried.
        override var accessibilityViewIsModal: Bool {
            get { !reachesApp }
            set {}
        }

        /// With the app live behind a low sheet, a touch beside the sheet lands on the clear root: it goes on to
        /// the app's window.
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            let hit = super.hitTest(point, with: event)
            let reaches = reachesApp // TRIAL: read once, for the answer and for the note
            let returned = reaches && (hit === self || hit === rootViewController?.view) ? nil : hit
            // TRIAL: notes the ask, and changes nothing of the answer.
            let what = hit === self ? "window" : hit != nil && hit === rootViewController?.view ? "root" : "other"
            TrialHits.write(
                "ask event=\(event.map { String($0.type.rawValue) } ?? "none") at=\(TrialHits.at(point)) "
                    + "reachesApp=\(reaches) found=\(TrialHits.name(hit)) returned=\(TrialHits.name(returned)) "
                    + "is=\(what) chain=\(TrialHits.chain(hit))",
            )
            return returned
        }

        /// TRIAL, on try-ios-26 only: notes whether a touch came to this window, and to which view. It goes on as it
        /// came.
        override func sendEvent(_ event: UIEvent) {
            for touch in event.allTouches ?? [] where touch.window === self {
                guard touch.phase == .began || touch.phase == .ended || touch.phase == .cancelled else { continue }
                TrialHits.write(
                    "sent phase=\(touch.phase.rawValue) at=\(TrialHits.at(touch.location(in: self))) "
                        + "view=\(TrialHits.name(touch.view))",
                )
            }
            super.sendEvent(event)
        }

        /// Takes what the app's tree handed over, when the menu opens and at each change.
        func follow(_ environment: EnvironmentValues) {
            var environment = environment
            // What the app did to its own views, such as `.disabled`, is not said of the menu.
            environment.isEnabled = true
            environment.redactionReasons = []
            model.environment = environment
            // The app's light or dark, for the sheet's background and bars too. It is set on the menu's own window,
            // which can't reach the app's.
            overrideUserInterfaceStyle = environment.colorScheme == .dark ? .dark : .light
        }

        /// Closes once nothing of the menu's is on its way in or out, so that a question or a sheet that is still
        /// closing finishes first.
        func close() {
            isAskedToClose = true
            // No sheet on the screen, nothing to wait for.
            guard let sheet = rootViewController?.presentedViewController else { return leave() }
            for controller in [sheet] + sheet.putUp where controller.isBeingPresented || controller.isBeingDismissed {
                guard let transition = controller.transitionCoordinator else { continue }
                transition.animate(alongsideTransition: nil) { [weak self] _ in
                    Task { @MainActor in self?.close() }
                }
                return
            }
            model.isClosing = true
        }

        private func leave() {
            let leaving = leaving
            self.leaving = nil
            leaving?()
        }
    }

    /// TRIAL, on try-ios-26 only, never for master: what the tap test of a question is told of the menu window's hit
    /// tests and touches, in the file it names. With no name, nothing is written.
    @MainActor
    private enum TrialHits {
        static let path = ProcessInfo.processInfo.environment["TRAIL_LOG_HITS"]

        static func write(_ line: String) {
            guard let path else { return }
            let text = Data("\(Date().timeIntervalSince1970) \(line)\n".utf8)
            guard let file = FileHandle(forWritingAtPath: path) else {
                FileManager.default.createFile(atPath: path, contents: text)
                return
            }
            defer { try? file.close() }
            _ = try? file.seekToEnd()
            try? file.write(contentsOf: text)
        }

        static func name(_ view: UIView?) -> String {
            // Without what is between a generic's brackets: it is long, and holds spaces.
            view.map { String(String(describing: type(of: $0)).prefix { $0 != "<" }) } ?? "nil"
        }

        static func chain(_ view: UIView?) -> String {
            var names: [String] = []
            var next = view?.superview
            while let above = next {
                names.append(name(above))
                next = above.superview
            }
            return names.joined(separator: "<")
        }

        static func at(_ point: CGPoint) -> String {
            "\(Int(point.x.rounded())),\(Int(point.y.rounded()))"
        }
    }

    private extension UIViewController {
        /// What this one, or any it holds, has put up, and what that has put up in turn. A controller may be in it
        /// more than once. By UIKit's header the root puts a question up unless a controller in between asks to, and
        /// then the sheet's own `presentedViewController` doesn't say it, so every controller is asked.
        var putUp: [UIViewController] {
            let own = presentedViewController.map { [$0] + $0.putUp } ?? []
            return own + children.flatMap(\.putUp)
        }
    }

    /// What an open menu follows: the app's environment as it changes, the height the sheet rests at, and whether the
    /// app's code asked it to close.
    @Observable
    @MainActor
    final class MenuModel {
        var environment: EnvironmentValues
        /// Holds only for heights the app named: where it names none, nothing writes it.
        var detent: PresentationDetent
        var isClosing = false

        init(environment: EnvironmentValues, detent: PresentationDetent) {
            self.environment = environment
            self.detent = detent
        }
    }

    /// The heights the app named, said on the sheet. With none, the menu's view says them, by its rows.
    private struct NamedHeights: ViewModifier {
        let heights: Set<PresentationDetent>
        @Binding var selection: PresentationDetent

        func body(content: Content) -> some View {
            if heights.isEmpty {
                content
            } else {
                content.presentationDetents(heights, selection: $selection)
            }
        }
    }

    /// The window's clear root, which puts up the system's sheet as soon as it is there.
    private struct MenuHost: View {
        let menu: Shadowfax
        @Bindable var model: MenuModel
        let heights: Set<PresentationDetent>
        let liveHeight: PresentationDetent?
        let closed: () -> Void
        @State private var isShown = false

        var body: some View {
            Color.clear
                .ignoresSafeArea()
                .onAppear { isShown = true }
                .sheet(isPresented: $isShown, onDismiss: closed) {
                    menu.surround(AnyView(MenuView(menu: menu, goesByRows: heights.isEmpty) { isShown = false }))
                        .modifier(NamedHeights(heights: heights, selection: $model.detent))
                        .presentationBackgroundInteraction(liveHeight.map { .enabled(upThrough: $0) } ?? .automatic)
                        .presentationContentInteraction(.scrolls)
                }
                .onChange(of: model.isClosing) { isShown = false }
                // The app's environment, its own objects too. It is set here, outside `.sheet`, so that the sheet and
                // what is in it set what belongs to their own trees over it.
                .environment(\.self, model.environment)
        }
    }
#endif
