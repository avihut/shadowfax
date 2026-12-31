import Foundation

/// Opens the menu when the app was launched with this argument, for a UI test or an agent that drives the app.
///
/// ```swift
/// static let menu = Shadowfax { LaunchArgument(); Rows { … } }
/// // and in the test: app.launchArguments += ["-openDebugMenu", "YES"]
/// ```
///
/// iOS reads launch arguments in pairs, so give it a value, as above: alone it takes the argument after it for its own.
///
/// The menu opens once in a launch, when the second lock lets the package start: in a TestFlight build a moment after
/// the launch, and in a customer's install never.
public struct LaunchArgument: DebugExtension {
    private let argument: String
    private let arguments: [String]

    /// Makes the trigger. It does nothing until the menu is attached.
    ///
    /// - Parameter argument: What the app is launched with.
    public init(_ argument: String = "-openDebugMenu") {
        self.init(argument, among: ProcessInfo.processInfo.arguments)
    }

    init(_ argument: String, among arguments: [String]) {
        self.argument = argument
        self.arguments = arguments
    }

    /// Opens the menu, where the app was launched with the argument.
    public func attach(to menu: Shadowfax) {
        guard arguments.contains(argument) else { return }
        // Once the menu has started the rest of its extensions, and the app's view has settled.
        Task { [weak menu] in
            menu?.open()
        }
    }
}
