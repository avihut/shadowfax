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

    /// The heights the menu's sheet rests at. With none given, a menu whose rows fit rests at the height they need and
    /// can be pulled to the full one, and a menu whose rows don't has the full height alone. A menu that is already
    /// open
    /// keeps the heights it opened with.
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
    ///   - liveBehindLowest: At the lowest height the app behind is not dimmed and takes touches, and VoiceOver
    ///     reaches it, so that what a row changes is seen at once. Not above that height, and not under a question.
    @discardableResult
    func sheet(heights: [SheetHeight], liveBehindLowest: Bool = false) -> Shadowfax {
        self.heights = heights
        isLiveBehind = liveBehindLowest && !heights.isEmpty
        return self
    }
}

extension Shadowfax {
    var detents: Set<PresentationDetent> {
        heights.isEmpty ? [.large] : Set(heights.map(\.detent))
    }

    /// The lowest of the heights on a screen this tall, in whatever order the app gave them.
    func lowestHeight(on screen: CGFloat) -> SheetHeight? {
        heights.min { $0.points(on: screen) < $1.points(on: screen) }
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
