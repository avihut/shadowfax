import Foundation
@testable import Shadowfax
@testable import ShadowfaxDiagnostics
import Testing

/// Stands in for the windows: it notes what it was told of them.
@MainActor
private final class Windows {
    private static let appeared = Notification.Name("test.appeared")

    let center = CountingCenter()
    /// "all slow", "one slow" and so on.
    private(set) var told: [String] = []
    private(set) lazy var windows = SlowWindows(center: center, appeared: Self.appeared) { [unowned self] one, isSlow in
        told.append("\(one == nil ? "all" : "one") \(isSlow ? "slow" : "as before")")
    }

    func appear() {
        center.post(name: Self.appeared, object: self)
    }
}

@MainActor
struct SlowAnimationsTests {
    private let windows = Windows()

    @Test func `with the switch off no window is touched and nothing listens`() {
        let (switches, _) = emptySwitches()
        switches.open()

        follow(KeptSwitch("slow", in: switches), with: windows.windows)
        windows.appear()

        #expect(windows.told.isEmpty)
        #expect(windows.center.listeners == 0)
    }

    @Test func `left on, every window is slowed, and one that comes up later too, until it is turned off`() async {
        let (switches, _) = emptySwitches(left: ["slow": true])
        switches.open()
        let slow = KeptSwitch("slow", in: switches)

        follow(slow, with: windows.windows)
        windows.appear()
        #expect(windows.told == ["all slow", "one slow"])
        #expect(windows.center.listeners == 1)

        slow.isOn = false
        await settle()
        windows.appear()
        #expect(windows.told == ["all slow", "one slow", "all as before"])
        #expect(windows.center.listeners == 0)

        slow.isOn = true
        await settle()
        #expect(windows.told.last == "all slow")
        #expect(windows.center.listeners == 1)
    }

    @Test func `two that follow one switch leave one listener`() {
        let (switches, _) = emptySwitches(left: ["slow": true])
        switches.open()

        follow(KeptSwitch("slow", in: switches), with: windows.windows)
        follow(KeptSwitch("slow", in: switches), with: windows.windows)

        #expect(windows.center.listeners == 1)
        #expect(windows.told == ["all slow"])
    }
}

struct BuildInfoTests {
    @Test func `what is copied is a line for each value, then the app's own`() {
        let build = Build(version: "1.2.0", number: "41", model: "iPhone18,3", system: "26.1")

        let copied = build.copied(["Branch: main", "Commit: 9f8e"])

        #expect(copied == "Version: 1.2.0\nBuild: 41\nModel: iPhone18,3\niOS: 26.1\nBranch: main\nCommit: 9f8e")
    }
}
