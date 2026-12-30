#if canImport(UIKit)
    import SwiftUI
    import UIKit

    /// The environment the rows are to see, as the app's tree last handed it over.
    @MainActor
    final class KeptEnvironment {
        var environment: EnvironmentValues?

        func take(_ environment: EnvironmentValues, for menu: Shadowfax) {
            TemporaryTrace.note("environment handed over")
            self.environment = environment
            guard let window = menu.presented as? MenuWindow else { return }
            // The menu is a view tree of its own: it is told after this tree's update, not in the middle of it.
            Task { [environment] in
                TemporaryTrace.note("Task hands the menu the environment")
                window.model.environment = environment
            }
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
            TemporaryTrace.note("updateUIView, presented: \(menu.presented.map { "\(type(of: $0))" } ?? "nil")")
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
            // UIKit's own word on whether the app's window turned dark or light.
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: MenuAnchorView, _) in
                TemporaryTrace.note("anchor's traits: style \(view.traitCollection.userInterfaceStyle.rawValue)")
            }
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
            let _: Void = TemporaryTrace.note("MenuHost.body")
            Color.clear
                .ignoresSafeArea()
                .onAppear { isShown = true }
                .sheet(isPresented: $isShown, onDismiss: closed) {
                    // shortcut: the system's full height, also for a menu of one row, which the boards draw low.
                    // The task that lets the app pick the sheet's heights settles it.
                    MenuSheet(menu: menu, model: model) { isShown = false }
                }
                // The app's environment, its own objects too. It is set here, outside `.sheet`, so that the sheet and
                // what is in it set what belongs to their own trees over it.
                .environment(\.self, model.environment)
        }
    }

    private struct MenuSheet: View {
        let menu: Shadowfax
        let model: MenuModel
        let close: () -> Void

        var body: some View {
            let _: Void = TemporaryTrace.note("MenuSheet.body, scheme it pins: \(model.environment.colorScheme)")
            MenuView(menu: menu, close: close)
                // TEMPORARY: a launch argument leaves the scheme unpinned, to see whether the pin holds the app light.
                .preferredColorScheme(
                    UserDefaults.standard.bool(forKey: "ShadowfaxTemporaryNoPin") ? nil : model.environment.colorScheme,
                )
        }
    }
#endif
