#if canImport(UIKit)
    import SwiftUI
    import UIKit

    /// An empty view in the app's tree. It gives the menu the two things it needs from there: the environment the
    /// rows are to see, and a window to open over.
    struct MenuAnchor: UIViewRepresentable {
        let menu: Shadowfax

        func makeUIView(context _: Context) -> MenuAnchorView {
            MenuAnchorView()
        }

        func updateUIView(_ view: MenuAnchorView, context: Context) {
            view.menu = menu
            view.environment = context.environment
            (menu.presented as? MenuWindow)?.model.environment = context.environment
            view.connect()
        }
    }

    final class MenuAnchorView: UIView {
        var menu: Shadowfax?
        var environment = EnvironmentValues()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            connect()
        }

        func connect() {
            guard window != nil, let menu else { return }
            // shortcut: an app with several scenes opens the menu in the one attached or updated last. The real
            // thing picks the scene in front.
            menu.present = { [weak self] menu in
                guard let self, let window else { return nil }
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

        /// Nil when a menu is already up here, whichever value asked for it.
        init?(menu: Shadowfax, environment: EnvironmentValues, over appWindow: UIWindow) {
            guard let scene = appWindow.windowScene,
                  !scene.windows.contains(where: { $0 is MenuWindow && !$0.isHidden })
            else { return nil }
            model = MenuModel(environment: environment)
            below = scene.keyWindow
            super.init(windowScene: scene)

            // The keyboard sits above every window level, so it goes first.
            // shortcut: it does not come back when the menu closes. The real thing restores the field's focus.
            below?.endEditing(true)
            windowLevel = .alert + 1
            tintColor = appWindow.tintColor
            accessibilityViewIsModal = true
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
                    // shortcut: the system's full height, also for a menu of one row, which the boards draw low.
                    // The task that lets the app pick the sheet's heights settles it.
                    MenuSheet(menu: menu, model: model) { isShown = false }
                }
        }
    }

    private struct MenuSheet: View {
        let menu: Shadowfax
        let model: MenuModel
        let close: () -> Void

        var body: some View {
            MenuView(menu: menu, close: close)
                // The sheet is a tree of its own: it gets all of the app's environment, the app's own objects too.
                .environment(\.self, model.environment)
                .preferredColorScheme(model.environment.colorScheme)
        }
    }
#endif
