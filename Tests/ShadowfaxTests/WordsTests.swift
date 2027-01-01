import Foundation
@testable import Shadowfax
@testable import ShadowfaxDiagnostics
@testable import ShadowfaxReports
import Testing

private let repository = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// The catalog an app copies to replace the package's words.
private let catalog = repository.appending(path: "Sources/Shadowfax/Shadowfax.xcstrings")

/// The keys of a String Catalog and their values, which is all the test reads of one.
private struct Catalog: Decodable {
    struct Entry: Decodable {
        let localizations: [String: Localization]?
    }

    let strings: [String: Entry]
}

private struct Localization: Decodable {
    let stringUnit: StringUnit
}

private struct StringUnit: Decodable {
    let value: String
}

struct WordsTests {
    private let words = [
        Words.title, Words.noRows, Words.noRowsDetail, Words.tryAgain, Words.done, Words.copy, Words.stop,
        Words.share, Words.ok, Words.missing, Words.interrupted, Words.fileGone,
        Words.resetEverything, Words.resetQuestion, Words.resetDetail, Words.reset,
        DiagnosticsWords.slowAnimations, DiagnosticsWords.buildAndDevice, DiagnosticsWords.version,
        DiagnosticsWords.number, DiagnosticsWords.model, DiagnosticsWords.system, DiagnosticsWords.copyBuild,
        DiagnosticsWords.copied, DiagnosticsWords.slowAnimationsDetail,
        DiagnosticsWords.logs, DiagnosticsWords.logPart, DiagnosticsWords.search,
        DiagnosticsWords.clearSearch, DiagnosticsWords.allLines, DiagnosticsWords.errors,
        DiagnosticsWords.info, DiagnosticsWords.notice, DiagnosticsWords.error, DiagnosticsWords.fault,
        DiagnosticsWords.reading, DiagnosticsWords.unreadable, DiagnosticsWords.shareLog, DiagnosticsWords.noLines,
        DiagnosticsWords.noLinesDetail, DiagnosticsWords.allLeftOut, DiagnosticsWords.noneOfKind,
        DiagnosticsWords.installedFrom,
        DiagnosticsWords.installSimulator, DiagnosticsWords.installProvisioned, DiagnosticsWords.installTestFlight,
        DiagnosticsWords.installAppStore, DiagnosticsWords.installMarketplace, DiagnosticsWords.installWeb,
        DiagnosticsWords.installOther, DiagnosticsWords.installUnknown, DiagnosticsWords.language,
        DiagnosticsWords.textSize, DiagnosticsWords.leftToRight, DiagnosticsWords.rightToLeft, DiagnosticsWords.on,
        DiagnosticsWords.off,
        ReportsWords.reportIssue, ReportsWords.reportIssueDetail, ReportsWords.newReport, ReportsWords.to,
        ReportsWords.share, ReportsWords.prompt, ReportsWords.send, ReportsWords.asCaptured, ReportsWords.details,
        ReportsWords.open, ReportsWords.failed, ReportsWords.nothingYet, ReportsWords.staysHere, ReportsWords.sending,
        ReportsWords.stop, ReportsWords.sent, ReportsWords.sentDetail, ReportsWords.done, ReportsWords.notSent,
        ReportsWords.notSentDetail, ReportsWords.tryAgain, ReportsWords.back,
    ]

    /// Those with a name or a number put into them.
    private let filled = [
        ReportsWords.open("x"), ReportsWords.remove("x"), ReportsWords.parts(1, "x"), ReportsWords.parts(2, "x"),
        ReportsWords.goesToo("x", "y"), ReportsWords.unreadable("x"),
        DiagnosticsWords.nothingMatches("x"), DiagnosticsWords.noMatchDetail(1, since: "x"),
        DiagnosticsWords.noMatchDetail(2, since: "x"), DiagnosticsWords.noneOfKindDetail(1, since: "x"),
        DiagnosticsWords.noneOfKindDetail(2, since: "x"), DiagnosticsWords.lastLines(1, since: "x"),
        DiagnosticsWords.lastLines(2, since: "x"),
    ]

    @Test func `the catalog an app copies holds exactly the words the package asks for`() throws {
        let held = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog))

        #expect(Set(held.strings.keys) == Set((words + filled + [DiagnosticsWords.debug]).map(\.key)))
    }

    @Test func `each word is asked of the app's table, and is English where the app has none`() {
        for word in words {
            #expect(word.table == catalog.deletingPathExtension().lastPathComponent)
            #expect(String(localized: word) == word.key)
        }
    }

    @Test func `the level Debug has a key of its own, which the menu's title doesn't share`() throws {
        let held = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog))

        // The key isn't the word, so the catalog has to say what an app that copies it shows.
        #expect(held.strings[DiagnosticsWords.debug.key]?.localizations?["en"]?.stringUnit.value == "Debug")
        #expect(DiagnosticsWords.debug.key != Words.title.key)
        #expect(DiagnosticsWords.debug.table == catalog.deletingPathExtension().lastPathComponent)
        #expect(String(localized: DiagnosticsWords.debug) == "Debug")
    }

    @Test func `a word with something put into it is asked of the app's table too`() {
        #expect(filled.allSatisfy { $0.table == catalog.deletingPathExtension().lastPathComponent })
        #expect(String(localized: ReportsWords.parts(2, "5 KB")) == "2 parts, 5 KB.")
        #expect(String(localized: ReportsWords.parts(1, "5 KB")) == "1 part, 5 KB.")
    }

    /// A target with resources has a bundle of its own, and a build that links the package's object file without
    /// linking the product gets none copied: the app stops at the first use of it. So no target has any
    /// (docs/keeping-it-out.md, "Why the package carries no resources").
    @Test func `no target of the package has resources`() throws {
        let manifest = try String(contentsOf: repository.appending(path: "Package.swift"), encoding: .utf8)

        #expect(!manifest.contains("resources:"), "a target of the package may have no resources: see this test")
    }
}
