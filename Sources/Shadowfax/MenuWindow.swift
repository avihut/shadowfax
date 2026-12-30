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
            accessibilityViewIsModal = TemporaryWay.isModal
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
                // The app's environment, its own objects too. It is set here, outside `.sheet`: the sheet inherits
                // it and then sets what belongs to its own tree. Set inside the sheet, it would replace that too,
                // and the sheet's content was then missing from what VoiceOver and UI tests read.
                .modifier(TemporaryEnvironment(environment: TemporaryWay.isOutside ? model.environment : nil))
        }
    }

    private struct MenuSheet: View {
        let menu: Shadowfax
        let model: MenuModel
        let close: () -> Void

        var body: some View {
            MenuView(menu: menu, close: close)
                .modifier(TemporaryEnvironment(environment: TemporaryWay.isInside ? model.environment : nil))
                .preferredColorScheme(model.environment.colorScheme)
        }
    }

    /// TEMPORARY, to find which of two things kept the sheet's content out of the element list. Everything named
    /// `Temporary…` goes before this is merged, and leaves the way that is the default here.
    @MainActor
    enum TemporaryWay {
        private static var name: String {
            UserDefaults.standard.string(forKey: "ShadowfaxTemporaryWay") ?? ""
        }

        static var isOutside: Bool {
            name.isEmpty || name.hasPrefix("outside")
        }

        static var isInside: Bool {
            name.hasPrefix("inside")
        }

        static var wrapsAnchor: Bool {
            name.contains("wrapped")
        }

        static var isModal: Bool {
            !name.contains("not-modal")
        }
    }

    private struct TemporaryEnvironment: ViewModifier {
        let environment: EnvironmentValues?

        func body(content: Content) -> some View {
            if let environment {
                content.environment(\.self, environment)
            } else {
                content
            }
        }
    }
#endif
