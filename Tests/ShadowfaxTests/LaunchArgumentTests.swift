@testable import Shadowfax
import Testing

@MainActor
struct LaunchArgumentTests {
    private let stage = Stage()

    private func menu(_ kind: InstallKind, launchedWith arguments: [String]) -> Shadowfax {
        Shadowfax(title: nil, lock: lock(kind), switches: emptySwitches().switches) {
            LaunchArgument("-showTools", among: arguments)
        }
    }

    @Test func `launched with the argument, the menu opens once`() async {
        stage.attach(menu(.simulator, launchedWith: ["app", "-showTools", "YES"]))
        await settle()

        #expect(stage.shown == 1)
    }

    @Test(arguments: [
        ["app"], ["app", "-showToolsNow"], ["app", "-showTools", "NO"], ["app", "-showTools", "false"],
        ["app", "-showTools", "0"],
    ])
    func `launched without it, nothing opens`(arguments: [String]) async {
        stage.attach(menu(.simulator, launchedWith: arguments))
        await settle()

        #expect(stage.shown == 0)
    }

    @Test func `in a customer's install the argument opens nothing`() async {
        stage.attach(menu(.appStore, launchedWith: ["app", "-showTools"]))
        await settle()

        #expect(stage.shown == 0)
    }

    @Test func `the package's own argument is -openDebugMenu`() {
        #expect(Mirror(reflecting: LaunchArgument()).descendant("argument") as? String == "-openDebugMenu")
    }
}
