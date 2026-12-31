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
    final class MenuWindow: UIWindow {
        let model: MenuModel
        private weak var below: UIWindow?
        private let isLiveBehind: Bool

        /// Nil when a menu is already up here, whichever value asked for it.
        init?(menu: Shadowfax, environment: EnvironmentValues, over appWindow: UIWindow) {
            guard let scene = appWindow.windowScene,
                  !scene.windows.contains(where: { $0 is MenuWindow && !$0.isHidden })
            else { return nil }
            model = MenuModel(environment: environment)
            below = scene.keyWindow
            isLiveBehind = menu.isLiveBehind
            super.init(windowScene: scene)

            // The keyboard sits above every window level, so it goes first.
            // shortcut: it does not come back when the menu closes. The real thing restores the field's focus.
            below?.endEditing(true)
            windowLevel = .alert + 1
            tintColor = appWindow.tintColor
            follow(environment)
            // With the app live behind the sheet, it is there for VoiceOver and UI tests too.
            accessibilityViewIsModal = !isLiveBehind
            let host = UIHostingController(rootView: MenuHost(menu: menu, model: model) { [weak self, weak menu] in
                self?.remove()
                menu?.closed()
            })
            host.view.backgroundColor = .clear
            rootViewController = host
            makeKeyAndVisible()
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("MenuWindow is made in code")
        }

        /// With the app live behind a low sheet, a touch beside the sheet lands on the clear root: it goes on to
        /// the app's window.
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            let hit = super.hitTest(point, with: event)
            return isLiveBehind && (hit === self || hit === rootViewController?.view) ? nil : hit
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

        private func remove() {
            isHidden = true
            rootViewController = nil
            below?.makeKey()
        }
    }

    /// What an open menu follows: the app's environment as it changes.
    @Observable
    @MainActor
    final class MenuModel {
        var environment: EnvironmentValues

        init(environment: EnvironmentValues) {
            self.environment = environment
        }
    }

    /// The window's clear root, which puts up the system's sheet as soon as it is there.
    private struct MenuHost: View {
        let menu: Shadowfax
        let model: MenuModel
        let closed: () -> Void
        @State private var isShown = false

        var body: some View {
            Color.clear
                .ignoresSafeArea()
                .onAppear { isShown = true }
                .sheet(isPresented: $isShown, onDismiss: closed) {
                    // shortcut: with no heights from the app, the system's full height, also for a menu of one row,
                    // which the boards draw low. The real thing sizes the sheet to what is in it.
                    MenuView(menu: menu) { isShown = false }
                        .presentationDetents(menu.detents)
                        .presentationBackgroundInteraction(menu.backgroundInteraction)
                }
                // The app's environment, its own objects too. It is set here, outside `.sheet`, so that the sheet and
                // what is in it set what belongs to their own trees over it.
                .environment(\.self, model.environment)
        }
    }
#endif
