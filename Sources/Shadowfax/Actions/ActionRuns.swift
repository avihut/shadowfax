import Observation
import SwiftUI

typealias ActionWork = @MainActor (ActionProgress) async throws -> ActionEnding

/// One action's run, and how it ended. It lives here and not in its row, so closing the menu, going back or an
/// `if` around the row leaves it going, and the row shows it again.
@Observable
@MainActor
final class ActionRun {
    enum Phase {
        case idle
        case running
        /// `size` is that of the ending's file, in bytes.
        case done(ActionEnding, size: Int?)
        case failed(any Error, words: LocalizedStringResource?)
        /// The app was ended while it ran.
        case interrupted
    }

    private(set) var phase: Phase
    private(set) var progress = ActionProgress()
    private(set) var isStopping = false
    /// Nil once the action has ended: nothing of the package's is left then.
    @ObservationIgnored private(set) var task: Task<Void, Never>?
    /// The row has had the ending on the screen in the menu, so it is gone at the next opening.
    @ObservationIgnored var isSeen = false
    /// How many runs have ended: by it a row on the screen knows of an ending that looks as the last one did.
    private(set) var endings = 0
    /// Says the ending over the app once the menu closes. It is there while no row has had the ending on the screen.
    ///
    /// shortcut: an ending that comes during a swipe that is taken back is said at the close, though its row stayed
    /// on the screen. The real thing is told that the sheet stayed.
    @ObservationIgnored var unsaid: (@MainActor () -> Void)?
    /// The action asked for the menu to close.
    @ObservationIgnored var askedToClose = false
    /// The run whose action is going in this task, so that a close the action asks for is known as its own.
    @TaskLocal static var current: ActionRun?
    let id: String
    private let note: RunningNote?

    init(id: String, note: RunningNote?, phase: Phase) {
        self.id = id
        self.note = note
        self.phase = phase
    }

    /// Does nothing while a run is going.
    ///
    /// - Parameters:
    ///   - awake: Holds the screen on until the action ends, when given.
    ///   - work: The app's action.
    ///   - onError: What the app decides for an error.
    ///   - ended: Called once the run is over, unless Stop ended it.
    func start(
        awake: Awake? = nil,
        _ work: @escaping ActionWork,
        onError: (@MainActor (any Error) -> ActionFailure?)? = nil,
        ended: @escaping @MainActor (Phase, ActionFailure?) async -> Void = { _, _ in },
    ) {
        guard task == nil else { return }
        let progress = ActionProgress()
        self.progress = progress
        isStopping = false
        isSeen = false
        unsaid = nil
        askedToClose = false
        phase = .running
        note?.started(id)
        awake?.hold()
        task = Task {
            var failure: ActionFailure?
            do {
                let ending = try await ActionRun.$current.withValue(self) { try await work(progress) }
                if Task.isCancelled, let file = ending.file {
                    if ending.removingAfterwards {
                        remove(handedOver: file)
                    }
                    phase = .idle
                } else {
                    let size = ending.file.flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
                    phase = .done(ending, size: size)
                }
            } catch {
                // After Stop, whatever it threw is how it stopped.
                if Task.isCancelled {
                    phase = .idle
                } else {
                    failure = onError?(error)
                    phase = .failed(error, words: failure?.words)
                }
            }
            awake?.release()
            note?.ended(id)
            task = nil
            if case .idle = phase {
                return
            }
            endings += 1
            await ended(phase, failure)
        }
    }

    /// Cancels the action's task. The row shows it running until the action has come to an end.
    func stop() {
        guard let task else { return }
        isStopping = true
        task.cancel()
    }

    /// Puts up the share sheet for the ending's file. Where the file is gone, the row says so instead, beside the
    /// button that runs the action again.
    ///
    /// - Returns: Whether the file was found to be gone.
    @discardableResult
    func share(
        _ file: URL,
        show: @MainActor (URL, _ closed: @escaping @MainActor () -> Void) -> Bool = ShareSheet.show,
    ) -> Bool {
        if show(file, { self.shared(file) }) {
            return false
        }
        guard case let .done(ending, _) = phase, ending.file == file,
              !FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
        else { return false }
        phase = .failed(CocoaError(.fileNoSuchFile), words: Words.fileGone)
        return true
    }

    /// The ending's share sheet has closed. A file made for this one time is removed, and the row is done without
    /// it.
    func shared(_ file: URL) {
        guard case let .done(ending, _) = phase, ending.file == file, ending.removingAfterwards else { return }
        remove(handedOver: file)
        phase = .done(.done(missing: ending.missing), size: nil)
    }

    /// The menu has closed: an ending it showed is over.
    func forgetIfSeen() {
        guard isSeen, task == nil else { return }
        isSeen = false
        phase = .idle
    }
}

/// Removes a file the app said may be removed: that one file, by its full path. A folder is left alone.
func remove(handedOver file: URL) {
    var isFolder: ObjCBool = false
    guard file.isFileURL,
          FileManager.default.fileExists(atPath: file.path(percentEncoded: false), isDirectory: &isFolder),
          !isFolder.boolValue
    else { return }
    try? FileManager.default.removeItem(at: file)
}

/// The ids of the actions that are running, kept on the phone, so that the next launch can tell which ones the app
/// was ended in the middle of.
@MainActor
final class RunningNote {
    static let standard = RunningNote(kept: .standard)

    private let kept: Kept
    private let key = "running"
    /// What was running when the app was last ended, and no run of this launch has taken yet: read once, before
    /// this launch writes anything.
    private lazy var leftOver = written

    init(kept: Kept) {
        self.kept = kept
    }

    private var written: [String] {
        kept.value(for: key) as? [String] ?? []
    }

    /// Whether the app was ended while this one ran. True once in a launch. It stays noted until ``ended(_:)``, which
    /// is called when a row has said it, so that a row nobody saw says it at the next launch.
    func wasRunning(_ id: String) -> Bool {
        guard let index = leftOver.firstIndex(of: id) else { return false }
        leftOver.remove(at: index)
        return true
    }

    /// One entry for each run, so that two of one id, in two menus, are counted as two.
    func started(_ id: String) {
        _ = leftOver
        kept.set(written + [id], for: key)
    }

    func ended(_ id: String) {
        var ids = written
        if let index = ids.firstIndex(of: id) {
            ids.remove(at: index)
        }
        kept.set(ids.isEmpty ? nil : ids, for: key)
    }
}

/// The runs of one menu's rows, by the row's id, and what an ending needs of that menu. Nothing is made before a
/// row asks for its own.
@MainActor
final class ActionRuns {
    /// For a row that is on a screen of the app's own, in no menu. Its endings are only said by the row, and nothing
    /// is kept on the phone for it: only an open menu has asked the second lock.
    static let outsideMenus = ActionRuns(note: nil)

    /// Closes the menu, and is there only while it is up: the menu's view sets it.
    var close: (() -> Void)?
    /// Whether the menu is on its way off the screen, whoever asked: what appears in it then is read by nobody.
    var isLeaving: () -> Bool = { false }
    /// An ending asked for the menu to close, and it hasn't yet.
    private var isClosing = false
    var isAskedToClose: Bool {
        isClosing
    }

    /// Nil for the rows that are in no menu.
    private let note: RunningNote?
    private var runs: [String: ActionRun] = [:]
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(note: RunningNote? = .standard) {
        self.note = note
    }

    subscript(id: String) -> ActionRun {
        if let run = runs[id] {
            return run
        }
        let run = ActionRun(id: id, note: note, phase: note?.wasRunning(id) == true ? .interrupted : .idle)
        runs[id] = run
        return run
    }

    /// A row of this run is on the screen. An ending it shows is gone at the next opening, and is not said over the
    /// app. Not while the menu is closing: the row may be drawn on its way out, and nobody has read it.
    func showed(_ run: ActionRun) {
        guard run.task == nil, !isClosing, !isLeaving() else { return }
        // Only now is it said that the app was ended in the middle of it.
        if !run.isSeen, case .interrupted = run.phase {
            note?.ended(run.id)
        }
        run.isSeen = true
        run.unsaid = nil
    }

    /// What follows a run's end.
    ///
    /// - Parameters:
    ///   - sayingAll: Every ending is said when the menu is gone, not only a failure.
    ///   - say: Puts the ending up over the app.
    func ended(
        _ run: ActionRun,
        _ phase: ActionRun.Phase,
        _ failure: ActionFailure?,
        sayingAll: Bool,
        say: @escaping @MainActor () -> Void,
    ) async {
        if failure?.closesMenu == true {
            await closeMenu()
        }
        let isFailure = if case .failed = phase {
            true
        } else {
            false
        }
        // Rows in no menu are only said by themselves.
        if note != nil {
            if sayingAll || isFailure {
                if close == nil {
                    say()
                } else {
                    run.unsaid = say // unless a row shows it before the menu closes
                }
            }
            // The action asked for the menu to close, so the person has had what it does. A file is still theirs to
            // share, so an ending with one stays.
            if run.askedToClose, case let .done(ending, _) = phase, ending.file == nil {
                run.isSeen = true
                if close == nil {
                    run.forgetIfSeen()
                }
            }
        }
        failure?.then?()
    }

    /// Asks the menu to close and waits until it has: `close` is `menu.close()`, which lets a question or a sheet
    /// that is still closing finish first.
    private func closeMenu() async {
        guard let close else { return }
        isClosing = true
        await withCheckedContinuation {
            waiting.append($0)
            close()
        }
    }

    /// The menu has closed.
    func menuClosed() {
        close = nil
        isClosing = false
        for run in runs.values {
            run.unsaid?()
            run.unsaid = nil
            run.forgetIfSeen()
        }
        for continuation in waiting {
            continuation.resume()
        }
        waiting = []
    }
}
