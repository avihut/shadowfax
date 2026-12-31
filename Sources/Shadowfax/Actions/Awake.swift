#if canImport(UIKit)
    import UIKit
#endif

/// Keeps the screen from locking by itself while a long action runs: a locked phone suspends the app and cuts the
/// action off. Afterwards the app's setting is what it was before, and two actions at once keep it until the last
/// has ended. An app that turns it off meanwhile keeps it off.
@MainActor
final class Awake {
    static let screen = Awake(
        isOn: {
            #if canImport(UIKit)
                UIApplication.shared.isIdleTimerDisabled
            #else
                false
            #endif
        },
        turn: { isOn in
            #if canImport(UIKit)
                UIApplication.shared.isIdleTimerDisabled = isOn
            #endif
        },
    )

    private let isOn: () -> Bool
    private let turn: (Bool) -> Void
    private var holds = 0
    private var before = false

    init(isOn: @escaping () -> Bool, turn: @escaping (Bool) -> Void) {
        self.isOn = isOn
        self.turn = turn
    }

    func hold() {
        if holds == 0 {
            before = isOn()
            turn(true)
        }
        holds += 1
    }

    func release() {
        holds -= 1
        if holds == 0, isOn() {
            turn(before)
        }
    }
}
