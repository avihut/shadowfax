import Foundation
#if canImport(UIKit)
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
package struct Ending {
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
    static func line(of file: URL, size: Int?, isRightToLeft: Bool = Language.appReadsRightToLeft) -> String {
        let size = size.map { Int64($0).formatted(.byteCount(style: .file)) }
        return line([file.lastPathComponent, size].compactMap(\.self), isRightToLeft: isRightToLeft)
    }

    /// "Missing", and each name under it.
    static func lines(of missing: [String], isRightToLeft: Bool = Language.appReadsRightToLeft) -> String {
        let names = missing.map { line([$0], isRightToLeft: isRightToLeft) }
        return ([String(localized: Words.missing)] + names).joined(separator: "\n")
    }

    /// A line that the package starts with a name, the app's or a file's. Told no direction, a line runs the way its
    /// first letter does, so a Latin name would lay a Hebrew app's line out from the left. Where the app reads right to
    /// left, a mark (U+200F) starts the line from the right, and each part is set apart (U+2068, U+2069), so that it
    /// reads as it would alone. Elsewhere it is the parts with the dots between them, and nothing more.
    ///
    /// `package` for the composer, which lays out every part's lines with it, an app's own part as well as a ready-made
    /// one. A ready-made part never uses it in its own text.
    package static func line(_ parts: [String], isRightToLeft: Bool = Language.appReadsRightToLeft) -> String {
        guard isRightToLeft else { return parts.joined(separator: " · ") }
        return "\u{200F}" + parts.map { "\u{2068}\($0)\u{2069}" }.joined(separator: " · ")
    }

    /// UIKit's alert and not SwiftUI's, whose buttons don't keep their identifiers.
    ///
    /// - Parameter share: Run when the person asks to share the file.
    @MainActor
    func say(share: @escaping @MainActor () -> Void) {
        #if canImport(UIKit)
            let root = UIViewController()
            guard let window = OverWindow.make(root: root) else { return }
            let alert = UIAlertController(title: String(localized: title), message: message, preferredStyle: .alert)
            if file != nil {
                let action = UIAlertAction(title: String(localized: Words.share), style: .default) { _ in
                    window.remove()
                    share()
                }
                action.accessibilityIdentifier = "\(id).alert.share"
                alert.addAction(action)
            }
            let ok = UIAlertAction(title: String(localized: Words.ok), style: .cancel) { _ in window.remove() }
            ok.accessibilityIdentifier = "\(id).alert.ok"
            alert.addAction(ok)
            root.present(alert, animated: true)
        #endif
    }
}
