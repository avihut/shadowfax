import Foundation
import Shadowfax
import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

/// Which build of the app is on which iPhone: the app's version and build, how it was installed, the iPhone's model
/// and its iOS, the language and the text size, with a row that copies them. The same lines are in every report.
///
/// ```swift
/// BuildInfo { ["Branch: \(AppBuild.branch)"] }   // the app's own lines are copied under the package's
/// ```
public struct BuildInfo: DebugExtension {
    private let lines: @MainActor () -> [String]

    /// - Parameter lines: The app's own lines for what is copied and for a report, asked for at each.
    public init(lines: @escaping @MainActor () -> [String] = { [] }) {
        self.lines = lines
    }

    /// The values and the row that copies them.
    public var rows: some View {
        BuildRows(lines: lines)
    }

    /// The same lines as the row copies.
    public func collect(into report: inout ReportDraft) {
        report.add(String(localized: DiagnosticsWords.buildAndDevice), Build.here.copied(lines()))
    }
}

/// What is shown, and what is copied of it.
struct Build {
    let version: String
    let number: String
    let installed: String
    let model: String
    let system: String
    let language: String
    let textSize: String

    /// One line each, then the app's own.
    func copied(_ lines: [String]) -> String {
        let own = [
            (DiagnosticsWords.version, version),
            (DiagnosticsWords.number, number),
            (DiagnosticsWords.installedFrom, installed),
            (DiagnosticsWords.model, model),
            (DiagnosticsWords.system, system),
            (DiagnosticsWords.language, language),
            (DiagnosticsWords.textSize, textSize),
        ].map { "\(String(localized: $0.0)): \($0.1)" }
        return (own + lines).joined(separator: "\n")
    }

    @MainActor static var here: Build {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let patch = version.patchVersion == 0 ? "" : ".\(version.patchVersion)"
        return Build(
            version: info["CFBundleShortVersionString"] as? String ?? "?",
            number: info["CFBundleVersion"] as? String ?? "?",
            installed: String(localized: name(of: InstallKind.current)),
            model: hardware,
            system: "\(version.majorVersion).\(version.minorVersion)\(patch)",
            language: language,
            textSize: textSize,
        )
    }

    // shortcut: where only the system can say and no menu has asked it, which is a menu that starts for customers,
    // it reads as unknown. The real thing asks, with a limit on the wait.
    static func name(of kind: InstallKind?) -> LocalizedStringResource {
        guard let kind else { return DiagnosticsWords.installUnknown }
        return switch kind {
        case .simulator: DiagnosticsWords.installSimulator
        case .provisioned: DiagnosticsWords.installProvisioned
        case .testFlight: DiagnosticsWords.installTestFlight
        case .appStore: DiagnosticsWords.installAppStore
        case .marketplace: DiagnosticsWords.installMarketplace
        case .web: DiagnosticsWords.installWeb
        case .other: DiagnosticsWords.installOther
        case .newer: DiagnosticsWords.installUnknown
        }
    }

    /// The language the app runs in, and which way it reads: "English, left to right".
    @MainActor
    private static var language: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        let name = Locale.current.localizedString(forIdentifier: code) ?? code
        #if canImport(UIKit)
            let isRightToLeft = UIApplication.shared.userInterfaceLayoutDirection == .rightToLeft
        #else
            let isRightToLeft = Locale.Language(identifier: code).characterDirection == .rightToLeft
        #endif
        let way = isRightToLeft ? DiagnosticsWords.rightToLeft : DiagnosticsWords.leftToRight
        return "\(name), \(String(localized: way))"
    }

    // shortcut: Apple's own short names for the sizes, which are not translated, as the model's identifier is not.
    // What the app holds the size to in its own views is not seen: this is the phone's setting.
    /// The text size set on the phone: "Large" is the one a phone starts with, and "AX1" and up are the sizes of
    /// Accessibility.
    @MainActor
    private static var textSize: String {
        #if canImport(UIKit)
            let names: [UIContentSizeCategory: String] = [
                .extraSmall: "xSmall", .small: "Small", .medium: "Medium", .large: "Large",
                .extraLarge: "xLarge", .extraExtraLarge: "xxLarge", .extraExtraExtraLarge: "xxxLarge",
                .accessibilityMedium: "AX1", .accessibilityLarge: "AX2", .accessibilityExtraLarge: "AX3",
                .accessibilityExtraExtraLarge: "AX4", .accessibilityExtraExtraExtraLarge: "AX5",
            ]
            return names[UIApplication.shared.preferredContentSizeCategory] ?? "?"
        #else
            return "?" // a Mac has no such setting, and the package builds there for its tests only
        #endif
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
            value(DiagnosticsWords.installedFrom, build.installed, "menu.build.installed")
            value(DiagnosticsWords.model, build.model, "menu.build.model")
            value(DiagnosticsWords.system, build.system, "menu.build.system")
            value(DiagnosticsWords.language, build.language, "menu.build.language")
            value(DiagnosticsWords.textSize, build.textSize, "menu.build.textSize")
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
