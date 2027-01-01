import SwiftUI

public extension Shadowfax {
    /// A height the menu's sheet can rest at.
    enum SheetHeight: Hashable, Sendable {
        /// This tall, in points.
        case points(CGFloat)
        /// Half the screen, as the system has it.
        case medium
        /// The whole screen but the top, as the system has it.
        case large
    }

    /// The heights the menu's sheet rests at. With none given, a menu of four rows or fewer comes up at half the
    /// screen and can be dragged to the full height. A longer menu has the full height alone, and so has every menu at
    /// an accessibility text size. The rows are counted when the menu opens: a row that appears later doesn't move the
    /// sheet. A menu that is already open keeps the heights it opened with.
    ///
    /// Scrolling a low menu scrolls it. Its grabber is what makes it taller.
    ///
    /// ```swift
    /// static let menu = Shadowfax { … }
    ///     .sheet(heights: [.points(320), .medium, .large], liveBehindLowest: true)
    /// ```
    ///
    /// - Parameters:
    ///   - heights: In any order. The sheet opens at the lowest, and the person drags it to the others.
    ///   - liveBehindLowest: At the lowest height the app behind is not dimmed and takes touches, so that what a row
    ///     changes is seen at once. Not above that height, and not under a question. Where it takes no touches, the
    ///     menu tells iOS that it alone is to be read. On an iPhone with iOS 27.3, VoiceOver read none of Trail Log's
    ///     list behind a full menu, a low one made tall, or under a question.
    @discardableResult
    func sheet(heights: [SheetHeight], liveBehindLowest: Bool = false) -> Shadowfax {
        self.heights = heights
        isLiveBehind = liveBehindLowest && !heights.isEmpty
        return self
    }
}

extension Shadowfax {
    /// The app's heights. None where it names none: the rows then say them (``RowsHeights``).
    var detents: Set<PresentationDetent> {
        Set(heights.map(\.detent))
    }

    /// The lowest of the heights on a screen this tall, in whatever order the app gave them.
    func lowestHeight(on screen: CGFloat) -> SheetHeight? {
        heights.min { $0.points(on: screen) < $1.points(on: screen) }
    }
}

/// The heights of one opening of a menu whose app names none. The first count decides for as long as the menu is
/// open, so that a row that appears doesn't move the sheet.
@MainActor
final class RowsHeights {
    private var first: Set<PresentationDetent>?

    // shortcut: the rows are counted, not measured: four tall rows scroll at half the screen, and five low ones come
    // up at the full height. The real thing sizes the sheet to what is in it, without drawing the rows twice.
    func detents(rows: Int, isTextVeryLarge: Bool) -> Set<PresentationDetent> {
        let detents = first ?? (rows <= 4 && !isTextVeryLarge ? [.medium, .large] : [.large])
        first = detents
        return detents
    }
}

extension Shadowfax.SheetHeight {
    var detent: PresentationDetent {
        switch self {
        case let .points(points): .height(points)
        case .medium: .medium
        case .large: .large
        }
    }

    /// About how tall it is on a screen this tall: enough to say which of two is lower.
    func points(on screen: CGFloat) -> CGFloat {
        switch self {
        case let .points(points): points
        case .medium: screen / 2
        case .large: screen
        }
    }
}
