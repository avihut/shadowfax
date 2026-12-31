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

    /// The heights the menu's sheet rests at. With none given it has the large one alone. A menu that is already open
    /// may take new heights when something in the app's environment changes, but it keeps from its opening whether
    /// touches go on to the app.
    ///
    /// ```swift
    /// static let menu = Shadowfax { … }
    ///     .sheet(heights: [.points(320), .medium, .large], liveBehindLowest: true)
    /// ```
    ///
    /// - Parameters:
    ///   - heights: The lowest first. The sheet opens at it, and the person drags it to the others.
    ///   - liveBehindLowest: At the lowest height the app behind is not dimmed and takes touches, so that what a
    ///     row changes is seen at once.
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

    var backgroundInteraction: PresentationBackgroundInteraction {
        guard isLiveBehind, let lowest = heights.first else { return .automatic }
        return .enabled(upThrough: lowest.detent)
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
}
