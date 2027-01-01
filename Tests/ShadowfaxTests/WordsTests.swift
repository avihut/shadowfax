import Foundation
@testable import Shadowfax
import Testing

private let repository = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// The catalog an app copies to replace the package's words.
private let catalog = repository.appending(path: "Sources/Shadowfax/Shadowfax.xcstrings")

/// Where the one `LocalizedStringResource` of the package is made.
private let helper = "Shadowfax/Words.swift"

/// A word as the sources write it.
private struct Word {
    let key: String
    let english: String
    let others: [String: String]
}

/// Every source file of the package, by its path under `Sources`, without its comment lines. Read from the disk, so
/// that a product nobody names here is read too.
private func sources() throws -> [String: String] {
    let root = repository.appending(path: "Sources")
    var files: [String: String] = [:]
    for path in try FileManager.default.subpathsOfDirectory(atPath: root.path(percentEncoded: false))
        where path.hasSuffix(".swift") {
        let text = try String(contentsOf: root.appending(path: path), encoding: .utf8)
        files[path] = text.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.drop(while: \.isWhitespace).hasPrefix("//") }
            .joined(separator: "\n")
    }
    return files
}

private nonisolated(unsafe) let literal = #/"((?:[^"\\]|\\.)*)"/#

/// A text handed to a control, or made into a word, outside `Words.swift`.
private nonisolated(unsafe) let ownWords = [
    #/\b(?:Text|Button|Label|Toggle|Section|Picker|NavigationLink|ContentUnavailableView|ActionRow|SliderRow)\(\s*"/#,
    #/\b(?:LocalizedStringKey|NSLocalizedString)\(\s*"/#,
    #/\b(?:navigationTitle|accessibilityLabel|accessibilityHint|accessibilityValue)\(\s*"/#,
    #/\b(?:UIAlertController|UIAlertAction)\(title:\s*"/#,
    #/String\(localized:\s*"/#,
    #/LocalizedStringResource\??\s*=\s*"/#,
]

/// `Locale.current` and the phone's languages say nothing of the language the app runs in.
private nonisolated(unsafe) let thePhonesLanguage = #/Locale\.(?:current|autoupdatingCurrent|preferredLanguages)/#

/// A word as a `Words.swift` writes it: the key, the other languages and, for a text with a value in it, the English.
private nonisolated(unsafe) let call = #/
    Language\.word\( \s* "((?:[^"\\]|\\.)*)" \s* , \s*
    \[ ( (?: \s* \.\w+: \s* "(?:[^"\\]|\\.)*" ,? )* ) \s* \]
    (?: \s* , \s* english: \s* "((?:[^"\\]|\\.)*)" )?
/#
private nonisolated(unsafe) let translation = #/\.(\w+):\s*"((?:[^"\\]|\\.)*)"/#

// shortcut: every value counts as a text, which a catalog writes `%@`. A number's is `%lld`: say which when a word
// holds one.

/// A literal's text as the catalog holds it: a value in it is `%@` there.
private func plain(_ literal: Substring) -> String {
    String(literal)
        .replacing(#/\\\((?:[^()]|\([^()]*\))*\)/#, with: "%@")
        .replacing(#/\\(["\\])/#) { String($0.output.1) }
}

/// What is wrong with any source file, `Words.swift` or not.
private func faults(anywhere text: String, path: String) -> [String] {
    var faults: [String] = []
    if text.matches(of: #/LocalizedStringResource\(/#).count != (path == helper ? 1 : 0) {
        faults.append("\(path): makes a LocalizedStringResource of its own: write the word with Language.word")
    }
    if ownWords.contains(where: { text.contains($0) }) {
        faults.append("\(path): shows a text that is no word of a Words.swift")
    }
    if text.contains(thePhonesLanguage) {
        faults.append("\(path): asks for the phone's language, not the app's")
    }
    if !path.hasSuffix("/Words.swift"), text.contains(#/Language\.word\(/#) {
        faults.append("\(path): writes a word outside a Words.swift")
    }
    return faults
}

/// The words of one `Words.swift`, and what is wrong with how they are written.
private func words(in text: String, path: String) -> (words: [Word], faults: [String]) {
    var words: [Word] = []
    var faults: [String] = []
    let languages = Set(Language.allCases.map(\.rawValue)).subtracting(["en"])
    let read = text.matches(of: call)
    if read.count != text.matches(of: #/Language\.word\(/#).count {
        faults.append("\(path): a word is not written as literals, which this test can't read")
    }
    for match in read {
        let others = Dictionary(
            match.output.2.matches(of: translation).map { (String($0.output.1), plain($0.output.2)) },
            uniquingKeysWith: { first, _ in first },
        )
        let key = plain(match.output.1)
        words.append(Word(key: key, english: match.output.3.map(plain) ?? key, others: others))
        for language in languages where others[language, default: ""].isEmpty {
            faults.append("\(path): “\(key)” lacks \(language)")
        }
    }
    guard let start = text.firstRange(of: #/enum \w*Words\b/#) else {
        return (words, faults + ["\(path): holds no `enum …Words`"])
    }
    let members = text[start.upperBound...].split(separator: #/\bstatic\s+(?:var|let|func)\b/#).dropFirst()
    for member in members where member.matches(of: #/Language\.word\(/#).count != 1 {
        faults.append("\(path): not one word: static\(member.prefix(40))")
    }
    return (words, faults)
}

/// The words of the sources, and what is wrong with them, one line each.
private func read(_ files: [String: String]) -> (words: [Word], faults: [String]) {
    var all: [Word] = []
    var wrong: [String] = []
    for (path, text) in files.sorted(by: { $0.key < $1.key }) {
        wrong += faults(anywhere: text, path: path)
        if path.hasSuffix("/Words.swift") {
            let file = words(in: text, path: path)
            all += file.words
            wrong += file.faults
        }
    }
    return (all, wrong)
}

/// A String Catalog, as far as the test reads it.
private struct Catalog: Decodable {
    let strings: [String: Entry]
}

private struct Entry: Decodable {
    let localizations: [String: Localization]
}

private struct Localization: Decodable {
    let stringUnit: Unit
}

private struct Unit: Decodable {
    let value: String
}

struct WordsTests {
    @Test func `every word of every product has every language`() throws {
        let (words, faults) = try read(sources())

        #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
        #expect(words.count > 20, "the sources' words were not read")
    }

    @Test func `the catalog an app copies holds every language's line for every word`() throws {
        let held = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog))
        let words = try read(sources()).words

        #expect(Set(held.strings.keys) == Set(words.map(\.key)))
        for word in words {
            let lines = held.strings[word.key]?.localizations.mapValues(\.stringUnit.value) ?? [:]
            #expect(lines == word.others.merging(["en": word.english]) { first, _ in first }, "\(word.key)")
        }
    }

    /// What the test above is worth: a product nobody has heard of yet, written each way that would slip a word past
    /// its Hebrew.
    @Test(arguments: [
        ("New/Words.swift", #"enum NewWords { static var send: R { Language.word("Send", []) } }"#),
        ("New/Words.swift", #"enum NewWords { static var send: R { Language.word("Send", [.he: ""]) } }"#),
        ("New/Words.swift", #"enum NewWords { static let send: LocalizedStringResource = "Send" }"#),
        ("New/Words.swift", #"enum NewWords { static var send: R { LocalizedStringResource("Send") } }"#),
        ("New/Words.swift", #"enum NewWords { static var send: R { Language.word(key, [.he: "x"]) } }"#),
        ("New/Words.swift", #"extension Words { static var send: R { Language.word("Send", [.he: "x"]) } }"#),
        ("New/View.swift", #"Text("Send")"#),
        ("New/View.swift", #"Button("Send", action: send)"#),
        ("New/View.swift", #".navigationTitle("Send")"#),
        ("New/View.swift", #"let title = Language.word("Send", [.he: "x"])"#),
        ("New/View.swift", "Locale.current.language"),
    ])
    func `a word that would slip past its Hebrew is a fault`(path: String, text: String) {
        #expect(!read([path: text]).faults.isEmpty)
    }

    @Test func `a word with a value in it is read with the value's place marked`() {
        let text = #"""
        enum NewWords { static func gone(_ name: String) -> R {
            Language.word("“%@” is gone.", [.he: "“\(name)” איננו."], english: "“\(name)” is gone.")
        } }
        """#
        let (words, faults) = read(["New/Words.swift": text])

        #expect(faults.isEmpty)
        #expect(words.map(\.english) == ["“%@” is gone."])
        #expect(words.map(\.others) == [["he": "“%@” איננו."]])
    }

    @Test(arguments: [
        (["en"], Language.en), // an app with no Hebrew, on a Hebrew phone
        (["he"], .he), (["he-IL"], .he), (["he_IL"], .he), (["iw"], .he), (["iw-IL"], .he),
        (["en-GB"], .en), (["fr"], .en), (["Base"], .en), ([], .en),
        (["fr", "he"], .en), // the first is the one the app runs in
    ])
    func `the language is the app's first localization, by its code`(localizations: [String], language: Language) {
        #expect(Language(localizations) == language)
    }

    @Test func `an app with Hebrew and English reads in English on a French phone`() {
        let runsIn = Bundle.preferredLocalizations(from: ["he", "en"], forPreferences: ["fr-FR"])

        #expect(Language(runsIn) == .en)
    }

    @Test func `a word is asked of the app's table and is written in the language where the app has none`() {
        let english = Language.word("Close", [.he: "סגירה"], in: .en)
        let hebrew = Language.word("Close", [.he: "סגירה"], in: .he)

        #expect(english.table == catalog.deletingPathExtension().lastPathComponent)
        #expect(String(localized: english) == "Close")
        #expect(String(localized: hebrew) == "סגירה")
    }

    @Test func `a word with a value in it holds the value in every language`() {
        let name = "trips.csv"
        func gone(_ language: Language) -> String {
            String(localized: Language.word(
                "“%@” is gone.", [.he: "“\(name)” איננו."], english: "“\(name)” is gone.", in: language,
            ))
        }

        #expect(gone(.en) == "“trips.csv” is gone.")
        #expect(gone(.he) == "“trips.csv” איננו.")
    }

    /// An app's catalog, compiled: a folder a language, each with its table. What is looked up in it for the package's
    /// "Close", with the app running in `language`.
    private func close(in language: Language, appHas tables: [String: String]) throws -> String {
        let app = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).bundle")
        defer { try? FileManager.default.removeItem(at: app) }
        for (code, line) in tables {
            let folder = app.appending(path: "\(code).lproj")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try line.write(to: folder.appending(path: "Shadowfax.strings"), atomically: true, encoding: .utf8)
        }
        let word = Language.word("Close", [.he: "סגירה"], in: language)
        return String(localized: LocalizedStringResource(
            "Close", defaultValue: word.defaultValue, table: word.table,
            locale: Locale(identifier: language.rawValue), bundle: .atURL(app),
        ))
    }

    @Test func `the app's own word wins in each language it gives it in`() throws {
        let both = ["en": "\"Close\" = \"Shut\";", "he": "\"Close\" = \"לסגור\";"]

        #expect(try close(in: .he, appHas: both) == "לסגור")
        #expect(try close(in: .en, appHas: both) == "Shut")
        #expect(try close(in: .he, appHas: ["en": "\"Close\" = \"Shut\";", "he": "\"Stop\" = \"x\";"]) == "סגירה")
    }

    /// Why an app gives a word it replaces in all its languages (docs/keeping-it-out.md, "Words of your own"): with no
    /// Hebrew table of its own, its English line is shown in Hebrew too, and the package's Hebrew is never asked.
    @Test func `an app's English line with no Hebrew table takes the Hebrew away`() throws {
        #expect(try close(in: .he, appHas: ["en": "\"Close\" = \"Shut\";"]) == "Shut")
    }

    /// A target with resources has a bundle of its own, and a build that links the package's object file without
    /// linking the product gets none copied: the app stops at the first use of it. So no target has any
    /// (docs/keeping-it-out.md, "Why the package carries no resources").
    @Test func `no target of the package has resources`() throws {
        let manifest = try String(contentsOf: repository.appending(path: "Package.swift"), encoding: .utf8)

        #expect(!manifest.contains("resources:"), "a target of the package may have no resources: see this test")
    }
}
