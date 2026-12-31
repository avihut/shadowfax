import Observation

/// A switch that stays as it was set, from one launch to the next, until it is set again or the menu's values are put
/// back (``Shadowfax/resetKept()``).
///
/// ```swift
/// static let grid = KeptSwitch("map.grid")
///
/// Toggle("Show the grid", isOn: Bindable(TestTools.grid).isOn)   // a row of the menu
/// if TestTools.grid.isOn { GridOverlay() }                       // a screen of the app, which follows it
/// ```
///
/// It is off until it is turned on. Before the second lock of a menu of the app's has opened, and in a customer's
/// install, it reads as off and writes nothing, whatever was kept. Two switches of one name are one switch.
///
/// It is observed as any `@Observable` value is: a view that reads it is drawn again when it changes. Nothing else
/// watches it.
@MainActor
@Observable
public final class KeptSwitch {
    private let name: String
    @ObservationIgnored private let switches: Switches

    /// - Parameter name: What it is kept as. The package's own begin with `shadowfax.`.
    public convenience init(_ name: String) {
        self.init(name, in: .shared)
    }

    init(_ name: String, in switches: Switches) {
        self.name = name
        self.switches = switches
    }

    /// Whether it is on.
    public var isOn: Bool {
        get { switches.on.contains(name) }
        set { switches.set(newValue, name) }
    }
}

/// The switches as they stand: read once from what the package keeps, when the second lock has opened.
@MainActor
@Observable
final class Switches {
    static let shared = Switches(kept: .standard)
    private static let key = "switches"

    /// The names of those that are on.
    private(set) var on: Set<String> = []
    @ObservationIgnored private var isOpen = false
    @ObservationIgnored private let kept: Kept

    init(kept: Kept) {
        self.kept = kept
    }

    /// A menu's second lock has opened: from now on the switches are read and written.
    func open() {
        guard !isOpen else { return }
        isOpen = true
        let all = kept.value(for: Self.key) as? [String: Bool] ?? [:]
        on = Set(all.filter(\.value).keys)
    }

    func set(_ isOn: Bool, _ name: String) {
        guard isOpen, on.contains(name) != isOn else { return }
        if isOn {
            on.insert(name)
        } else {
            on.remove(name)
        }
        kept.set(Dictionary(uniqueKeysWithValues: on.map { ($0, true) }), for: Self.key)
    }

    /// Every switch off, and nothing of them kept.
    func reset() {
        guard isOpen else { return }
        on = []
        kept.set(nil, for: Self.key)
    }
}
