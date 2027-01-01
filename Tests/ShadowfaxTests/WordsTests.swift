import Foundation
@testable import Shadowfax
@testable import ShadowfaxDiagnostics
@testable import ShadowfaxReports
import Testing

private let repository = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// The catalog an app copies to replace the package's words.
private let catalog = repository.appending(path: "Sources/Shadowfax/Shadowfax.xcstrings")

/// The keys of a String Catalog, which is all the test reads of one.
private struct Catalog: Decodable {
    struct Entry: Decodable {}
    let strings: [String: Entry]
}

struct WordsTests {
    private let words = [
        Words.title, Words.noRows, Words.noRowsDetail, Words.tryAgain, Words.done, Words.copy, Words.stop,
        Words.share, Words.ok, Words.missing, Words.interrupted, Words.fileGone,
        Words.resetEverything, Words.resetQuestion, Words.resetDetail, Words.reset,
        DiagnosticsWords.slowAnimations, DiagnosticsWords.buildAndDevice, DiagnosticsWords.version,
        DiagnosticsWords.number, DiagnosticsWords.model, DiagnosticsWords.system, DiagnosticsWords.copyBuild,
        DiagnosticsWords.copied, DiagnosticsWords.slowAnimationsDetail,
        ReportsWords.reportIssue, ReportsWords.reportIssueDetail, ReportsWords.newReport, ReportsWords.to,
        ReportsWords.share, ReportsWords.prompt, ReportsWords.send, ReportsWords.asCaptured, ReportsWords.details,
        ReportsWords.open, ReportsWords.gettingReady, ReportsWords.failed, ReportsWords.nothingYet,
        ReportsWords.staysHere, ReportsWords.sending,
        ReportsWords.stop, ReportsWords.sent, ReportsWords.sentDetail, ReportsWords.done, ReportsWords.notSent,
        ReportsWords.notSentDetail, ReportsWords.tryAgain, ReportsWords.back,
    ]

    /// Those with a name or a number put into them.
    private let filled = [
        ReportsWords.open("x"), ReportsWords.remove("x"), ReportsWords.parts(1, "x"), ReportsWords.parts(2, "x"),
        ReportsWords.goesToo("x", "y"), ReportsWords.unreadable("x"),
    ]

    @Test func `the catalog an app copies holds exactly the words the package asks for`() throws {
        let held = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog))

        #expect(Set(held.strings.keys) == Set((words + filled).map(\.key)))
    }

    @Test func `each word is asked of the app's table, and is English where the app has none`() {
        for word in words {
            #expect(word.table == catalog.deletingPathExtension().lastPathComponent)
            #expect(String(localized: word) == word.key)
        }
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
