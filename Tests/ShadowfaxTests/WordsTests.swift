import Foundation
@testable import Shadowfax
@testable import ShadowfaxDiagnostics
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
        Words.title, Words.close, Words.noRows, Words.noRowsDetail, Words.tryAgain, Words.done, Words.copy, Words.stop,
        Words.share, Words.ok, Words.missing, Words.interrupted, Words.fileGone,
        Words.resetEverything, Words.resetQuestion, Words.resetDetail, Words.reset,
        DiagnosticsWords.slowAnimations, DiagnosticsWords.buildAndDevice, DiagnosticsWords.version,
        DiagnosticsWords.number, DiagnosticsWords.model, DiagnosticsWords.system, DiagnosticsWords.copyBuild,
        DiagnosticsWords.copied, DiagnosticsWords.slowAnimationsDetail,
    ]

    @Test func `the catalog an app copies holds exactly the words the package asks for`() throws {
        let held = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog))

        #expect(Set(held.strings.keys) == Set(words.map(\.key)))
    }

    @Test func `each word is asked of the app's table, and is English where the app has none`() {
        for word in words {
            #expect(word.table == catalog.deletingPathExtension().lastPathComponent)
            #expect(String(localized: word) == word.key)
        }
    }

    /// A target with resources has a bundle of its own, and a build that links the package's object file without
    /// linking the product gets none copied: the app stops at the first use of it. So no target has any
    /// (docs/keeping-it-out.md, "Why the package carries no resources").
    @Test func `no target of the package has resources`() throws {
        let manifest = try String(contentsOf: repository.appending(path: "Package.swift"), encoding: .utf8)

        #expect(!manifest.contains("resources:"), "a target of the package may have no resources: see this test")
    }
}
