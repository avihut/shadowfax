import CoreText
import Foundation
@testable import Shadowfax
import Testing

/// The places of `part`'s letters, laid out as a label lays out a line that is told no direction: which of them stand
/// left of which, and how far along each is.
private func places(of part: String, in text: String) -> [(letter: Int, x: CGFloat)] {
    let range = (text as NSString).range(of: part)
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text))
    let runs = CTLineGetGlyphRuns(line) as NSArray
    return runs.flatMap { item -> [(letter: Int, x: CGFloat)] in
        let run = item as! CTRun // swiftlint:disable:this force_cast
        let count = CTRunGetGlyphCount(run)
        var letters = [CFIndex](repeating: 0, count: count)
        var points = [CGPoint](repeating: .zero, count: count)
        CTRunGetStringIndices(run, CFRange(), &letters)
        CTRunGetPositions(run, CFRange(), &points)
        return zip(letters, points).filter { range.contains($0.0) }.map { ($0.0 - range.location, $0.1.x) }
    }.sorted { $0.x < $1.x }
}

/// The lines the package starts with a name, the app's or a file's.
struct NameLineTests {
    /// A Latin file name and name, a Hebrew name, a Hebrew file name, and one that ends in what has no direction.
    private static let names = ["trail-log-trips.csv", "Quillwort Marsh", "ביצת הגומא", "טיולים.csv", "Marsh (2)"]

    @Test(arguments: names, ["12 kB", "128 בייט"])
    func `from the right, the name stands right of the size, and each reads as it would alone`(
        name: String, size: String,
    ) throws {
        let line = Ending.line([name, size], isRightToLeft: true)
        let leftOfName = try #require(places(of: name, in: line).first?.x)
        let rightOfSize = try #require(places(of: size, in: line).last?.x)

        #expect(leftOfName > rightOfSize)
        for part in [name, size] {
            #expect(places(of: part, in: line).map(\.letter) == places(of: part, in: part).map(\.letter), "\(part)")
        }
    }

    /// What the mark is for: with none, a Latin name takes a Hebrew line to the left.
    @Test func `told nothing, a line that begins with a Latin name runs from the left`() throws {
        let line = Ending.line(["trips.csv", "128 בייט"], isRightToLeft: false)

        #expect(try #require(places(of: "trips.csv", in: line).last?.x) < places(of: "128", in: line)[0].x)
    }

    @Test(arguments: names)
    func `from the right, each missing name is a line of its own from the right`(name: String) {
        let lines = Ending.lines(of: [name], isRightToLeft: true).split(separator: "\n")

        #expect(lines.last == "\u{200F}\u{2068}\(name)\u{2069}")
    }

    @Test(arguments: names)
    func `from the left, the lines are what they were, byte for byte`(name: String) {
        let file = URL(filePath: "/exports").appending(path: name)

        #expect(Ending.line(of: file, size: 5, isRightToLeft: false).utf8.elementsEqual("\(name) · 5 bytes".utf8))
        #expect(Ending.line(of: file, size: nil, isRightToLeft: false).utf8.elementsEqual(name.utf8))
        #expect(Ending.lines(of: [name], isRightToLeft: false).utf8.elementsEqual("Missing\n\(name)".utf8))
    }

    @Test(arguments: [
        (["he"], true), (["iw"], true), (["ar-EG"], true), (["fa"], true), (["en"], false), (["Base"], false),
        (["en", "he"], false), ([], false),
    ])
    func `an app reads right to left by its first localization`(localizations: [String], isRightToLeft: Bool) {
        #expect(Language.readsRightToLeft(localizations) == isRightToLeft)
    }
}
