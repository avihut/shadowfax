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
            // What is above the top safe area is never the sheet's.
            let room = appWindow.bounds.height - appWindow.safeAreaInsets.top - appWindow.safeAreaInsets.bottom
            let host = UIHostingController(rootView: MenuHost(
                menu: menu,
                model: model,
                // Rows that didn't fit when they were last seen open in full at once, with nothing to measure.
                heights: menu.heights.isEmpty && !menu.rowsOverflow ? nil : menu.detents,
                liveHeight: liveHeight,
                room: room,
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

        /// The app behind takes touches and is there for VoiceOver only while the sheet rests at the height it is live
        /// behind, with no question or sheet of a row's over it.
        private var reachesApp: Bool {
            model.detent == liveHeight && rootViewController?.presentedViewController?.presentedViewController == nil
        }

        /// It is asked for each time, since the height and what is over the sheet change while the menu is up.
        override var accessibilityViewIsModal: Bool {
            get { !reachesApp }
            set {}
        }

        /// With the app live behind a low sheet, a touch beside the sheet lands on the clear root: it goes on to
        /// the app's window.
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            let hit = super.hitTest(point, with: event)
            return reachesApp && (hit === self || hit === rootViewController?.view) ? nil : hit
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
            var next = rootViewController?.presentedViewController
            guard next != nil else { return leave() } // no sheet on the screen to wait for
            while let controller = next {
                if controller.isBeingPresented || controller.isBeingDismissed,
                   let transition = controller.transitionCoordinator {
                    transition.animate(alongsideTransition: nil) { [weak self] _ in
                        Task { @MainActor in self?.close() }
                    }
                    return
                }
                next = controller.presentedViewController
            }
            model.isClosing = true
        }

        private func leave() {
            let leaving = leaving
            self.leaving = nil
            leaving?()
        }
    }

    /// What an open menu follows: the app's environment as it changes, the height the sheet rests at, and whether the
    /// app's code asked it to close.
    @Observable
    @MainActor
    final class MenuModel {
        var environment: EnvironmentValues
        var detent: PresentationDetent
        var isClosing = false

        init(environment: EnvironmentValues, detent: PresentationDetent) {
            self.environment = environment
            self.detent = detent
        }
    }

    /// The window's clear root, which puts up the system's sheet as soon as it knows how tall to.
    private struct MenuHost: View {
        let menu: Shadowfax
        @Bindable var model: MenuModel
        /// The app's heights. Nil with none: the rows say how tall the sheet rests.
        let heights: Set<PresentationDetent>?
        let liveHeight: PresentationDetent?
        /// The most a sheet can show of rows.
        let room: CGFloat
        let closed: () -> Void
        @State private var isShown = false
        /// The height the rows need, where they fit and the app gave no heights.
        @State private var fitted: CGFloat?
        @State private var measured: CGFloat?

        var body: some View {
            ZStack {
                Color.clear
                    .ignoresSafeArea()
                    .onAppear { isShown = heights != nil }
                    .sheet(isPresented: $isShown, onDismiss: closed) {
                        menu.surround(AnyView(MenuView(menu: menu, close: { isShown = false }, measured: remember)))
                            .presentationDetents(detents, selection: $model.detent)
                            .presentationBackgroundInteraction(liveHeight.map { .enabled(upThrough: $0) } ?? .automatic)
                            .presentationContentInteraction(.scrolls)
                    }
                if heights == nil, !isShown {
                    measure
                }
            }
            .onChange(of: model.isClosing) { isShown = false }
            // The app's environment, its own objects too. It is set here, outside `.sheet`, so that the sheet and
            // what is in it set what belongs to their own trees over it.
            .environment(\.self, model.environment)
        }

        /// Keeps whether the rows fit, for the next opening, where the app gave no heights.
        private var remember: ((CGFloat) -> Void)? {
            menu.heights.isEmpty ? { menu.rowsOverflow = $0 >= room } : nil
        }

        private var detents: Set<PresentationDetent> {
            heights ?? fitted.map { [.height($0), .large] } ?? [.large]
        }

        /// The menu laid out and not seen, so that the sheet opens at the height its rows need, at once.
        ///
        /// shortcut: the rows are made once more for it, and their `onAppear` and `task` run in it too, at each opening
        /// but those after rows that didn't fit. The real thing measures the sheet's own rows, which SwiftUI's sheet
        /// can't before it is up.
        private var measure: some View {
            menu.surround(AnyView(MenuView(menu: menu, close: {}, measured: { height in
                let first = measured == nil
                measured = height
                // On the next turn: the list may say more than one height while it fills.
                if first {
                    Task { show() }
                }
            })))
            .hidden()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            // Should no height ever be told, the menu opens all the same, in full.
            .task {
                try? await Task.sleep(for: .milliseconds(500))
                show()
            }
        }

        private func show() {
            guard !isShown, !model.isClosing else { return }
            if let measured {
                if measured < room {
                    fitted = measured
                    model.detent = .height(measured)
                } else {
                    menu.rowsOverflow = true
                }
            }
            isShown = true
        }
    }
#endif
