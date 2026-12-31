@testable import Shadowfax
import SwiftUI
import Testing

/// What binary arithmetic gives, and how the app would write the same number. The types are said outright: left to
/// work them out, the compiler gives up.
private let slid: [(Double, String)] = [
    (Double(3) * 0.1, "0.3"),
    (Double(15) * 0.1, "1.5"),
    (Double(4) * 0.25 + 0.5, "1.5"),
    (Double(16) * 0.05, "0.8"),
    (Double(12), "12.0"),
    (Double(3) * -0.1, "-0.3"),
]

@MainActor
struct SliderRowTests {
    @Test(arguments: slid)
    func `what a slider writes is the number as the app would write it`(value: Double, written: String) {
        #expect(String(SliderRow.rounded(value)) == written)
    }
}

@MainActor
struct SheetTests {
    @Test func `with no heights the sheet is large alone, and the app behind is not live`() {
        let menu = Shadowfax {}

        #expect(menu.detents == [.large])
        #expect(!menu.isLiveBehind)
        #expect(!Shadowfax {}.sheet(heights: [], liveBehindLowest: true).isLiveBehind)
    }

    @Test func `the heights an app gives are the sheet's, and the first is the one it is live behind`() {
        let menu = Shadowfax {}.sheet(heights: [.points(320), .medium, .large], liveBehindLowest: true)

        #expect(menu.detents == [.height(320), .medium, .large])
        #expect(menu.isLiveBehind)
        #expect(menu.heights.first == .points(320))
    }

    @Test func `heights alone leave the app behind dimmed`() {
        #expect(!Shadowfax {}.sheet(heights: [.medium]).isLiveBehind)
    }
}
