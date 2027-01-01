import Foundation
import Observation
import Shadowfax
import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

/// A switch that slows every window's animations to a fifth of their speed, such as sheets and pushes, in windows
/// that open later too. It stays on from one launch to the next until it is turned off.
///
/// ```swift
/// SlowAnimations()
/// ```
///
/// With it off, nothing of it runs and no window is touched. With it on, one observer is left while the menu is closed:
/// it hears of a window that comes up, to slow it too, and runs at no other time.
///
/// It sets the speed of each window's layer, and not everything goes by that. Measured on an iOS 27.2 simulator, a view
/// moved by `withAnimation` keeps its speed. That was one kind of animation in one test, not all of SwiftUI. Whatever
/// is drawn frame by frame is to be expected to keep its speed too, which was not measured. No test times a sheet or a
/// push: the tap tests read the speed that was set.
///
/// A report says whether it is on.
///
/// In a customer's install nothing is read and nothing is slowed, whatever was left on.
public struct SlowAnimations: DebugExtension {
    private let slow = KeptSwitch("shadowfax.slowAnimations")

    /// Makes the switch.
    public init() {}

    /// Slows what was left slow, and follows the switch from then on.
    public func attach(to _: Shadowfax) {
        #if canImport(UIKit)
            follow(slow, with: .shared)
        #endif
    }

    /// Whether the switch is on.
    public func collect(into report: inout ReportDraft) {
        report.add(
            String(localized: DiagnosticsWords.slowAnimations),
            String(localized: slow.isOn ? DiagnosticsWords.on : DiagnosticsWords.off),
        )
    }

    /// The switch.
    public var rows: some View {
        Toggle(isOn: Bindable(slow).isOn) {
            Text(DiagnosticsWords.slowAnimations)
            Text(DiagnosticsWords.slowAnimationsDetail)
        }
        .accessibilityIdentifier("menu.slowAnimations")
    }
}

/// Tells the windows of the switch now, and again at each change of it.
///
/// A change is heard by observation, which waits for it and runs nothing meanwhile.
@MainActor
func follow(_ slow: KeptSwitch, with windows: SlowWindows) {
    let isOn = withObservationTracking {
        slow.isOn
    } onChange: {
        // It is told before the change is made: looked at on the next turn.
        Task { @MainActor in follow(slow, with: windows) }
    }
    windows.slow(isOn)
}

/// The windows' speed. The one observer is there only while they are slowed.
@MainActor
final class SlowWindows {
    private let center: NotificationCenter
    private let appeared: Notification.Name
    /// Sets the speed of the window that is given, and with none given of every window.
    private let set: @MainActor (AnyObject?, _ isSlow: Bool) -> Void
    private var observer: (any NSObjectProtocol)?

    init(
        center: NotificationCenter,
        appeared: Notification.Name,
        set: @escaping @MainActor (AnyObject?, Bool) -> Void,
    ) {
        self.center = center
        self.appeared = appeared
        self.set = set
    }

    func slow(_ isOn: Bool) {
        if isOn, observer == nil {
            observer = center.addObserver(forName: appeared, object: nil, queue: .main) { [weak self] note in
                nonisolated(unsafe) let window = note.object as AnyObject? // posted and heard on the main thread
                MainActor.assumeIsolated { self?.set(window, true) }
            }
            set(nil, true)
        } else if !isOn, let observer {
            center.removeObserver(observer)
            self.observer = nil
            set(nil, false)
        }
    }
}

#if canImport(UIKit)
    extension SlowWindows {
        static let shared = SlowWindows(
            center: .default,
            appeared: UIWindow.didBecomeVisibleNotification,
        ) { one, isSlow in
            let all = UIApplication.shared.connectedScenes.flatMap { ($0 as? UIWindowScene)?.windows ?? [] }
            for window in (one as? UIWindow).map({ [$0] }) ?? all {
                window.layer.speed = isSlow ? 0.2 : 1
            }
        }
    }
#endif
