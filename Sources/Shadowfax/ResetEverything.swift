import SwiftUI

public extension Shadowfax {
    /// Puts back everything the menu keeps: every ``KeptSwitch`` is off again. What the app keeps is its own.
    ///
    /// Does nothing before a menu's second lock has opened, and in a customer's install.
    static func resetKept() {
        Switches.shared.reset()
    }
}

/// One row that puts back everything the menu keeps, and then runs the app's own steps, after asking.
///
/// ```swift
/// ResetEverything { try await store.removeEverything() }
/// ```
///
/// The package's part is done first: the steps may end in rebuilding the app's screens with ``Shadowfax/close(then:)``,
/// or in leaving the app. Should they throw, the switches are back all the same, the row says what went wrong, and
/// pressing it again does no harm.
public struct ResetEverything: DebugExtension {
    private let switches: Switches
    private let steps: @MainActor () async throws -> Void

    /// - Parameter steps: What the app puts back of its own.
    public init(_ steps: @escaping @MainActor () async throws -> Void = {}) {
        self.init(switches: .shared, steps)
    }

    init(switches: Switches, _ steps: @escaping @MainActor () async throws -> Void) {
        self.switches = switches
        self.steps = steps
    }

    /// The row, in a section of its own, clear of what destroys nothing.
    public var rows: some View {
        Section {
            ActionRow(
                Words.resetEverything, id: "menu.reset", role: .destructive,
                ask: {
                    .init(Words.resetQuestion, message: Words.resetDetail, confirm: Words.reset)
                },
                action: run,
            )
        }
    }

    func run() async throws {
        switches.reset()
        try await steps()
    }
}
