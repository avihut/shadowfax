import Foundation
import Shadowfax
import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

/// Which build of the app is on which iPhone: the app's version and build, the iPhone's model and its iOS, with a row
/// that copies them.
///
/// ```swift
/// BuildInfo { ["Branch: \(AppBuild.branch)"] }   // the app's own lines are copied under the package's
/// ```
public struct BuildInfo: DebugExtension {
    private let lines: @MainActor () -> [String]

    /// - Parameter lines: The app's own lines for what is copied, asked for at each copy.
    public init(lines: @escaping @MainActor () -> [String] = { [] }) {
        self.lines = lines
    }

    /// The four values and the row that copies them.
    public var rows: some View {
        BuildRows(lines: lines)
    }
}

/// What is shown, and what is copied of it.
struct Build {
    let version: String
    let number: String
    let model: String
    let system: String

    /// One line each, then the app's own.
    func copied(_ lines: [String]) -> String {
        let own = [
            (DiagnosticsWords.version, version),
            (DiagnosticsWords.number, number),
            (DiagnosticsWords.model, model),
            (DiagnosticsWords.system, system),
        ].map { "\(String(localized: $0.0)): \($0.1)" }
        return (own + lines).joined(separator: "\n")
    }

    static var here: Build {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let patch = version.patchVersion == 0 ? "" : ".\(version.patchVersion)"
        return Build(
            version: info["CFBundleShortVersionString"] as? String ?? "?",
            number: info["CFBundleVersion"] as? String ?? "?",
            model: hardware,
            system: "\(version.majorVersion).\(version.minorVersion)\(patch)",
        )
    }

    // shortcut: the identifier, not the name it is sold under, as in a report. A table of names would go stale.
    /// The hardware's model, such as `iPhone18,3`: the same for every phone of that model.
    private static var hardware: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated
        }
        var system = utsname()
        uname(&system)
        let machine = withUnsafeBytes(of: &system.machine) { String(bytes: $0.prefix { $0 != 0 }, encoding: .utf8) }
        return machine ?? "unknown"
    }
}

private struct BuildRows: View {
    let lines: @MainActor () -> [String]
    private let build = Build.here

    var body: some View {
        Section {
            value(DiagnosticsWords.version, build.version, "menu.build.version")
            value(DiagnosticsWords.number, build.number, "menu.build.number")
            value(DiagnosticsWords.model, build.model, "menu.build.model")
            value(DiagnosticsWords.system, build.system, "menu.build.system")
            CopyRow { build.copied(lines()) }
        } header: {
            Text(DiagnosticsWords.buildAndDevice)
        }
    }

    private func value(_ title: LocalizedStringResource, _ value: String, _ id: String) -> some View {
        LabeledContent {
            Text(verbatim: value)
        } label: {
            Text(title)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}

/// Copies, and says so for a moment, to VoiceOver too.
private struct CopyRow: View {
    let text: @MainActor () -> String
    @State private var copies = 0
    @State private var isCopied = false

    var body: some View {
        Button {
            #if canImport(UIKit)
                UIPasteboard.general.string = text()
            #endif
            isCopied = true
            copies += 1
            AccessibilityNotification.Announcement(String(localized: DiagnosticsWords.copied)).post()
        } label: {
            Text(isCopied ? DiagnosticsWords.copied : DiagnosticsWords.copyBuild)
        }
        .accessibilityIdentifier("menu.build.copy")
        // It ends by itself, and with the row. A second copy starts it over.
        .task(id: copies) {
            guard isCopied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                isCopied = false
            }
        }
    }
}
