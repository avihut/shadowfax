// This file imports no UIKit: with it, the compiler has been reported not to find `AppDistributor`.
import Foundation
#if canImport(MarketplaceKit)
    import MarketplaceKit
#endif

/// How this copy of the app came to be on the phone, as far as the second lock can tell.
///
/// ```swift
/// switch InstallKind.current {
/// case .testFlight?: "a tester's"
/// default: "something else"
/// }
/// ```
///
/// Apple adds kinds, so more cases may come: a `switch` over this wants a `default`.
public enum InstallKind: Sendable {
    /// Runs in the simulator, which no store build does.
    case simulator
    /// Carries a provisioning profile that lists devices or is for all of an organisation's: an install from Xcode,
    /// ad hoc or enterprise. A store profile does neither.
    case provisioned
    /// Installed by TestFlight: a tester's copy.
    case testFlight
    /// Installed from the App Store: a customer's copy.
    case appStore
    /// Installed from a marketplace other than Apple's.
    case marketplace
    /// Installed from a developer's website, where the system allows that.
    case web
    /// What the system calls an enterprise or education program's.
    case other
    /// A kind Apple added after this was written. It stays shut until somebody has looked at it.
    case newer

    /// How this copy got here, as far as it can be told without asking: the simulator and a profile for testing say
    /// so themselves, and the system's answer is the one the second lock was given. Nil where neither says: before
    /// that answer, and in a menu made with `startsForCustomers: true`, which never asks.
    ///
    /// What proves each way of telling is in `docs/second-lock.md`.
    @MainActor public static var current: InstallKind? {
        atOnce(in: .main) ?? heard
    }

    /// The system's answer to the second lock, once it has one.
    @MainActor static var heard: InstallKind?

    /// The one place that says in which installs the package starts.
    var mayStart: Bool {
        switch self {
        case .simulator, .provisioned, .testFlight, .other: true
        case .appStore, .marketplace, .web, .newer: false
        }
    }

    /// What can be told at once, from the app itself. Nil where only the system can say.
    static func atOnce(in app: Bundle) -> InstallKind? {
        // shortcut: an iPhone app's places only. On Mac Catalyst the profile has another path and there is no system to
        // ask, and visionOS has none to ask either, so a build for them stays shut unless the app starts for customers.
        // The real thing reads their profile and finds what tells their installs apart.
        #if targetEnvironment(simulator)
            .simulator
        #else
            hasTestProfile(app) ? .provisioned : nil
        #endif
    }

    /// The profile holds device ids and the team: two key names are looked for, and nothing of it is kept or logged.
    /// A profile that can't be read counts as none.
    private static func hasTestProfile(_ app: Bundle) -> Bool {
        guard let file = app.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profile = try? Data(contentsOf: file)
        else { return false }
        return ["ProvisionedDevices", "ProvisionsAllDevices"].contains {
            profile.range(of: Data("<key>\($0)</key>".utf8)) != nil
        }
    }

    /// What the system says. It can take a long time or never come back, and it shows the person nothing. Nil when
    /// the system couldn't say.
    static func asked() async -> InstallKind? {
        #if canImport(MarketplaceKit)
            do {
                return switch try await AppDistributor.current {
                case .appStore: .appStore
                case .testFlight: .testFlight
                case .marketplace: .marketplace
                case .web: .web
                case .other: .other
                @unknown default: .newer
                }
            } catch {
                return nil
            }
        #else
            nil
        #endif
    }
}
