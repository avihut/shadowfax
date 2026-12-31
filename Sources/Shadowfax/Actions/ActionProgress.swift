import Observation
import SwiftUI

/// How far an action has got. The row hands one to its action, which says it here.
///
/// An action that can be stopped also looks for cancellation, with `try Task.checkCancellation()` between its
/// steps: Stop cancels its task.
@Observable
@MainActor
public final class ActionProgress {
    /// Nil until the action says how far it is.
    private(set) var fraction: Double?
    private(set) var detail: LocalizedStringResource?

    /// Makes one. A row makes its own: this is for an app that calls its action from somewhere else.
    public init() {}

    /// Says how far the action has got.
    ///
    /// ```swift
    /// progress.update(done, of: trips.count, "\(done) of \(trips.count) trips")
    /// ```
    ///
    /// - Parameters:
    ///   - completed: How much is done.
    ///   - total: Of how much. With none or less, the row shows that it is busy, and no bar.
    ///   - detail: A smaller line under the row's title.
    public func update(_ completed: Int, of total: Int, _ detail: LocalizedStringResource? = nil) {
        fraction = total > 0 ? min(max(Double(completed) / Double(total), 0), 1) : nil
        self.detail = detail
    }
}
