// A TRIAL THAT IS NEVER MERGED: on the composer, the words of its two buttons and the marks around its values.
import XCTest

final class TrialTaps: XCTestCase {}

@MainActor
extension TrialTaps {
    func testTrialTheComposersButtonsSayWords() {
        for (language, cancel, send) in [("en", "Cancel", "Send"), ("he", "ביטול", "שליחה")] {
            let app = composer(in: language)
            XCTAssertEqual(element(app, "composer.cancel").label, cancel, language)
            XCTAssertEqual(element(app, "composer.send").label, send, language)
            picture("trial-composer-bar-\(language)")
            app.terminate()
        }
    }

    /// Every label of the Hebrew composer that holds a mark, written out, and then: one pair to a value, not two.
    func testTrialTheComposersValuesAreSetApartOnce() throws {
        let app = composer(in: "he")
        var labels: [String] = []
        func read(_ node: any XCUIElementSnapshot) {
            labels.append(node.label)
            if let value = node.value as? String {
                labels.append(value)
            }
            node.children.forEach(read)
        }
        try read(app.snapshot())
        let marks = ["\u{2066}": "<LRI>", "\u{2068}": "<FSI>", "\u{2069}": "<PDI>", "\u{200F}": "<RLM>"]
        func written(_ label: String) -> String {
            marks.reduce(label) { $0.replacingOccurrences(of: $1.key, with: $1.value) }
        }
        let marked = Set(labels.filter { written($0) != $0 }).map(written).sorted()
        let footers = Set(labels.filter { $0.contains("דגם המכשיר (") }).map(written).sorted()
        // VoiceOver's own: nothing of them is drawn, so a pair round the name is not asked for, only never two.
        let buttons = labels.filter { $0.hasPrefix("פתיחה: ") || $0.hasPrefix("הסרה: ") }.map(written)
        note("trial-marks", """
        marked:
        \(marked.joined(separator: "\n"))
        footer:
        \(footers.joined(separator: "\n"))
        open and remove:
        \(buttons.joined(separator: "\n"))
        """)

        XCTAssertFalse(footers.isEmpty, "the line about the model and the system wasn't read")
        for footer in footers {
            XCTAssertTrue(footer.contains("דגם המכשיר (<FSI>"), "the model is not set apart: \(footer)")
            XCTAssertTrue(footer.contains("(<FSI>iOS "), "the system is not set apart: \(footer)")
        }
        XCTAssertFalse(buttons.isEmpty, "no part's Open or Remove was read")
        for button in buttons {
            XCTAssertLessThanOrEqual(button.components(separatedBy: "<FSI>").count, 2, "two pairs round: \(button)")
        }
        let twice = marked.filter { $0.contains("<FSI><FSI>") }
        XCTAssertEqual(twice, [], "set apart twice")
    }

    private func composer(in language: String) -> XCUIApplication {
        let app = XCUIApplication()
        let locale = language == "he" ? "he_IL" : "en_US"
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        XCTAssertTrue(app.navigationBars[language == "he" ? "טיולים" : "Trips"].waitForExistence(timeout: 30))
        openByShake(app)
        element(app, "menu.report").tap()
        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 20))
        pause() // for the sheet to come to rest, and the parts to be made
        return app
    }
}
