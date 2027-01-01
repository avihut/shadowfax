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

    @Test func `a report says whether the switch is on`() async throws {
        var draft = ReportDraft()

        SlowAnimations().collect(into: &draft)

        let part = try #require(draft.parts.first)
        #expect(draft.parts.count == 1 && part.title == "Slow animations" && !part.isOffered)
        guard case let .text(text) = try await part.content() else {
            Issue.record("the part isn't text")
            return
        }
        #expect(text == "Off") // no lock has opened for the shared switches in this test, so it reads as off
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
        let build = Build(
            version: "1.2.0", number: "41", installed: "TestFlight", model: "iPhone18,3", system: "26.1",
            language: "English, left to right", textSize: "Large",
        )

        let copied = build.copied(["Branch: main", "Commit: 9f8e"])

        #expect(copied == """
        Version: 1.2.0
        Build: 41
        Installed from: TestFlight
        Model: iPhone18,3
        iOS: 26.1
        Language: English, left to right
        Text size: Large
        Branch: main
        Commit: 9f8e
        """)
    }

    @Test(arguments: [
        (InstallKind.testFlight, "TestFlight"), (.provisioned, "Xcode, ad hoc or enterprise"), (
            .simulator,
            "Simulator",
        ),
        (.appStore, "App Store"), (.marketplace, "Another marketplace"), (.web, "The web"),
        (.other, "An organisation’s program"), (.newer, "Unknown"),
    ])
    func `each kind of install has a name for the person`(kind: InstallKind, name: String) {
        #expect(String(localized: Build.name(of: kind)) == name)
    }

    @Test func `a kind that nobody has told is unknown`() {
        #expect(String(localized: Build.name(of: nil)) == "Unknown")
    }

    @MainActor
    @Test func `the build lines are in a report from the start, with the app's own`() async throws {
        var draft = ReportDraft()

        BuildInfo { ["Branch: main"] }.collect(into: &draft)

        let part = try #require(draft.parts.first)
        #expect(draft.parts.count == 1 && part.title == "Build and device" && !part.isOffered)
        guard case let .text(text) = try await part.content() else {
            Issue.record("the part isn't text")
            return
        }
        let names = text.split(separator: "\n").map { $0.prefix { $0 != ":" } }
        #expect(names == [
            "Version", "Build", "Installed from", "Model", "iOS", "Language", "Text size", "Branch",
        ])
    }
}
