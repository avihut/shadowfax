import Foundation
#if canImport(UIKit)
    import SwiftUI
    import UIKit

    /// A window of the package's own over everything, the menu too, for what must be seen whether the menu is up or
    /// not: the share sheet, and an ending when the menu is gone. It is there only while one of them is.
    final class OverWindow: UIWindow {
        private weak var below: UIWindow?

        /// Nil when the app has no scene to show anything in. A scene that is not in front will do: what is put
        /// there is seen when the app is.
        static func make(root: UIViewController) -> OverWindow? {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let order: [UIScene.ActivationState] = [.foregroundActive, .foregroundInactive, .background]
            guard let scene = order.lazy.compactMap({ state in scenes.first { $0.activationState == state } }).first
            else { return nil }
            return OverWindow(scene: scene, root: root)
        }

        private init(scene: UIWindowScene, root: UIViewController) {
            below = scene.keyWindow
            super.init(windowScene: scene)
            windowLevel = .alert + 2
            tintColor = below?.tintColor
            overrideUserInterfaceStyle = below?.traitCollection.userInterfaceStyle ?? .unspecified
            root.view.backgroundColor = .clear
            rootViewController = root
            makeKeyAndVisible()
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("OverWindow is made in code")
        }

        func remove() {
            isHidden = true
            rootViewController = nil
            below?.makeKey()
        }
    }
#endif

/// The system's share sheet for one file, over whatever is up.
@MainActor
enum ShareSheet {
    /// False when there is nothing to show it from, or no file.
    ///
    /// - Parameter closed: Run when the sheet is gone, whether or not anything was done with the file.
    static func show(_ file: URL, closed: @escaping @MainActor () -> Void) -> Bool {
        #if canImport(UIKit)
            let root = UIViewController()
            guard file.isFileURL, FileManager.default.fileExists(atPath: file.path(percentEncoded: false)),
                  let window = OverWindow.make(root: root)
            else { return false }
            let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
            sheet.completionWithItemsHandler = { [weak sheet] activity, completed, _, _ in
                // Backing out of a chosen action leaves the sheet up.
                if !completed, activity != nil, sheet?.presentingViewController != nil {
                    return
                }
                closed()
                window.remove()
            }
            // An iPad shows it as a popover, which needs a place to point from.
            sheet.popoverPresentationController?.sourceView = root.view
            sheet.popoverPresentationController?.sourceRect = CGRect(
                x: root.view.bounds.midX, y: root.view.bounds.midY, width: 0, height: 0,
            )
            sheet.popoverPresentationController?.permittedArrowDirections = []
            root.present(sheet, animated: true)
            return true
        #else
            return false
        #endif
    }
}

/// An ending, said over the app when the menu that would show it is gone.
struct Ending {
    let title: LocalizedStringResource
    let message: String
    /// The row's id.
    let id: String
    let file: URL?

    /// Nil for what is no ending to be said.
    init?(_ phase: ActionRun.Phase, done: LocalizedStringResource, failed: LocalizedStringResource, id: String) {
        switch phase {
        case let .done(how, size):
            var lines = how.file.map { [Ending.line(of: $0, size: size)] } ?? []
            if !how.missing.isEmpty {
                lines.append(Ending.lines(of: how.missing))
            }
            title = done
            message = lines.joined(separator: "\n")
            file = how.file
        case let .failed(error, words):
            title = failed
            message = words.map { String(localized: $0) } ?? error.localizedDescription
            file = nil
        case .idle, .running, .interrupted:
            return nil
        }
        self.id = id
    }

    /// The file's name and its size.
    static func line(of file: URL, size: Int?) -> String {
        let size = size.map { Int64($0).formatted(.byteCount(style: .file)) }
        return [file.lastPathComponent, size].compactMap(\.self).joined(separator: " · ")
    }

    /// "Missing", and each name under it.
    static func lines(of missing: [String]) -> String {
        ([String(localized: Words.missing)] + missing).joined(separator: "\n")
    }

    /// - Parameter share: Run when the person asks to share the file.
    @MainActor
    func say(share: @escaping @MainActor () -> Void) {
        #if canImport(UIKit)
            let host = UIHostingController(rootView: AnyView(EmptyView()))
            guard let window = OverWindow.make(root: host) else { return }
            host.rootView = AnyView(EndingAlert(ending: self, share: {
                window.remove()
                share()
            }, done: { window.remove() }))
        #endif
    }
}

#if canImport(UIKit)
    private struct EndingAlert: View {
        let ending: Ending
        let share: () -> Void
        let done: () -> Void
        @State private var isShown = false

        var body: some View {
            Color.clear
                .ignoresSafeArea()
                .onAppear { isShown = true }
                .alert(Text(ending.title), isPresented: $isShown) {
                    if ending.file != nil {
                        Button(action: share) {
                            Text(Words.share)
                        }
                        .accessibilityIdentifier("\(ending.id).alert.share")
                    }
                    Button(role: .cancel, action: done) {
                        Text(Words.ok)
                    }
                    .accessibilityIdentifier("\(ending.id).alert.ok")
                } message: {
                    Text(verbatim: ending.message)
                }
        }
    }
#endif
