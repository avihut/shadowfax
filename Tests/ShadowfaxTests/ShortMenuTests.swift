@testable import Shadowfax
import SwiftUI
import Testing

@MainActor
struct RowsHeightsTests {
    @Test(arguments: [0, 1, 3, 4])
    func `a menu of four rows or fewer rests at half the screen and can be full`(rows: Int) {
        #expect(RowsHeights().detents(rows: rows, isTextVeryLarge: false) == [.medium, .large])
    }

    @Test(arguments: [5, 40])
    func `a longer menu is full`(rows: Int) {
        #expect(RowsHeights().detents(rows: rows, isTextVeryLarge: false) == [.large])
    }

    @Test func `at an accessibility text size a short menu is full`() {
        #expect(RowsHeights().detents(rows: 1, isTextVeryLarge: true) == [.large])
    }

    @Test func `the first count decides for as long as the menu is open`() {
        let short = RowsHeights(), long = RowsHeights()
        _ = short.detents(rows: 3, isTextVeryLarge: false)
        _ = long.detents(rows: 9, isTextVeryLarge: false)

        #expect(short.detents(rows: 9, isTextVeryLarge: true) == [.medium, .large])
        #expect(long.detents(rows: 1, isTextVeryLarge: false) == [.large])
    }
}

#if canImport(AppKit)
    import AppKit

    /// What a row does on appearing is done once, in a short menu and in a long one. An iPhone's list is the taps'.
    @MainActor
    struct MenuRowsOnceTests {
        @Test(arguments: [3, 6])
        func `a row appears once and its task runs once`(rows: Int) {
            let counts = Counts()
            let menu = Shadowfax {
                Rows {
                    Text(verbatim: "Counted")
                        .onAppear { counts.appeared += 1 }
                        .task { counts.ran += 1 }
                    ForEach(1 ..< rows, id: \.self) { Text(verbatim: "Row \($0)") }
                }
            }
            _ = NSApplication.shared
            let host = NSHostingView(rootView: MenuView(menu: menu) {})
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 400, height: 800),
                styleMask: [], backing: .buffered, defer: false,
            )
            window.contentView = host
            for _ in 1 ... 3 {
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            }

            #expect(counts.appeared == 1)
            #expect(counts.ran == 1)
        }
    }

    @MainActor
    private final class Counts {
        var appeared = 0
        var ran = 0
    }
#endif
