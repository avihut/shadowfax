import Foundation
import os
#if canImport(UIKit)
    import UIKit
#endif

/// The second lock: whether the package may start in this install. It is shut until something says that this is
/// not a customer's install, and nothing waits for that. The answer is never kept for a later launch, since the build
/// a tester had can be the very one that goes to the store.
@MainActor
final class SecondLock {
    /// What the lock reads, so that a test can say it.
    struct Source {
        var atOnce: () -> InstallKind?
        /// Nil when the system couldn't say. It may take a long time, or never come back.
        var asked: @MainActor () async -> InstallKind?
        var center: NotificationCenter
        var cameToFront: Notification.Name
        var log: ShutLog
    }

    /// Nil while there is no answer.
    private(set) var isOpen: Bool?
    private let startsForCustomers: Bool
    private let source: Source
    /// Held only while there is no answer.
    private var listener: (any NSObjectProtocol)?
    private var opened: () -> Void = {}
    /// The calls to the system that have not come back.
    private var unanswered = 0

    init(startsForCustomers: Bool, source: Source = .system) {
        self.startsForCustomers = startsForCustomers
        self.source = source
    }

    isolated deinit {
        stopListening()
    }

    /// Finds out, and calls `then` if the answer is yes: before it returns where the app itself can tell, later
    /// where the system has to be asked. Until there is an answer it asks again when the app comes to the front.
    func start(_ then: @escaping () -> Void) {
        opened = then
        if startsForCustomers {
            answer(true)
        } else if let kind = source.atOnce() {
            hear(kind)
        } else {
            listener = source.center
                .addObserver(forName: source.cameToFront, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.ask() }
                }
            ask()
        }
    }

    /// Asks the system, while there is no answer. Each ask is a call of its own, so one that never comes back holds
    /// up no later one.
    func ask() {
        guard isOpen == nil else { return }
        // A call that never comes back ends nowhere, so the next ask is what can say so.
        if unanswered > 0 {
            source.log.say("Shut: the system hasn't answered yet.")
        }
        unanswered += 1
        Task { [weak self, asked = source.asked] in
            let kind = await asked()
            self?.unanswered -= 1
            self?.hear(kind)
        }
    }

    private func hear(_ kind: InstallKind?) {
        guard isOpen == nil else { return } // the first answer stands
        guard let kind else {
            source.log.say("Shut: the system didn't say how this app was installed.")
            return
        }
        if kind.mayStart {
            source.log.sayOpen()
        } else {
            source.log.say("Shut: a customer's install (\(kind)).")
        }
        answer(kind.mayStart)
    }

    private func answer(_ yes: Bool) {
        isOpen = yes
        stopListening()
        if yes {
            opened()
        }
        opened = {}
    }

    private func stopListening() {
        if let listener {
            source.center.removeObserver(listener)
        }
        listener = nil
    }
}

@MainActor
extension SecondLock.Source {
    /// What a phone says.
    static var system: Self {
        #if canImport(UIKit)
            let cameToFront = UIApplication.didBecomeActiveNotification
        #else
            let cameToFront = Notification.Name("SecondLock.cameToFront") // nothing shows on macOS
        #endif
        return Self(
            atOnce: { InstallKind.atOnce(in: .main) },
            asked: {
                let kind = await InstallKind.asked()
                InstallKind.heard = kind ?? InstallKind.heard // for `InstallKind.current`
                return kind
            },
            center: .default,
            cameToFront: cameToFront,
            log: .launch,
        )
    }
}

/// Says in Apple's log why the package is shut: one line in a launch for each reason, so that no reason hides
/// another, with nothing of the phone or the person. Where the answer turns out to be yes after such a line, one
/// more says so.
@MainActor
final class ShutLog {
    static let launch = ShutLog {
        Logger(subsystem: "Shadowfax", category: "SecondLock").notice("\($0, privacy: .public)")
    }

    private let write: (String) -> Void
    private var said: Set<String> = []

    init(_ write: @escaping (String) -> Void) {
        self.write = write
    }

    func say(_ line: String) {
        guard said.insert(line).inserted else { return }
        write(line)
    }

    /// The system's answer is yes. It is written only after a "Shut" line, so that the last line is the true state.
    func sayOpen() {
        guard !said.isEmpty else { return }
        say("Open: the system has answered.")
    }
}
