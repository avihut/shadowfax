import SwiftUI

/// A row that does something and shows how it went: running, done, or failed with the error's own words and a
/// button to try again.
///
/// ```swift
/// ActionRow("Load sample data", id: "menu.load") {
///     try await Samples.load()
/// }
/// ```
///
/// **A long action** is handed its progress and says how it ended. Its row shows a bar and a Stop button, the screen
/// doesn't lock by itself while it runs, and its ending can be a file for the share sheet:
///
/// ```swift
/// ActionRow("Export trips", id: "menu.export") { progress in
///     for (done, trip) in trips.enumerated() {
///         try Task.checkCancellation() // Stop
///         try await archive.add(trip)
///         progress.update(done + 1, of: trips.count, "\(done + 1) of \(trips.count) trips")
///     }
///     return .done(file: archive.url, removingAfterwards: true)
/// }
/// ```
///
/// **The action goes on when the row is gone.** Closing the menu, going back or an `if` around the row doesn't
/// cancel it, and the row shows it again when the menu opens. Only Stop cancels it. Runs are told apart by the menu
/// and the row's `id`, so two rows with one id in one menu share a run. An ending that the row has shown is gone at
/// the next opening.
///
/// When an action ends and the menu is closed, a long action says its ending over the app, and a plain one only a
/// failure. The same is said when the menu closes, of an ending that came while its row was out of sight: scrolled
/// away, more than half under the menu's title bar, or under a pushed screen. Scrolled back into sight before the
/// menu closes, the row has said it. A row under a sheet or a question counts as in sight. An action that ends in
/// ``Shadowfax/close(then:)`` leaves nothing on its row, unless it failed or ended in a file. When the app was ended
/// while an action ran, its row says so the next time the menu opens.
///
/// A row that destroys something belongs in a `Section` of its own, which keeps a clear gap from a harmless one
/// above it.
public struct ActionRow: View {
    /// What is asked before the action runs.
    public struct Question {
        let title: LocalizedStringResource
        let message: LocalizedStringResource?
        let confirm: LocalizedStringResource

        /// - Parameters:
        ///   - title: The question.
        ///   - message: A smaller line under it.
        ///   - confirm: The button that goes on. A tap beside the question puts it away, and on iOS 26 and later no
        ///     button that says no is shown with it. Before that iOS adds its own Cancel.
        public init(
            _ title: LocalizedStringResource,
            message: LocalizedStringResource? = nil,
            confirm: LocalizedStringResource,
        ) {
            self.title = title
            self.message = message
            self.confirm = confirm
        }
    }

    private let title: LocalizedStringResource
    private let id: String
    private let role: ButtonRole?
    private let running: LocalizedStringResource?
    private let done: LocalizedStringResource?
    private let failed: LocalizedStringResource?
    private let ask: (@MainActor () -> Question?)?
    private let onError: (@MainActor (any Error) -> ActionFailure?)?
    private let isLong: Bool
    private let work: ActionWork

    @Environment(\.actionRuns) private var menuRuns
    @State private var asked: Question?
    @State private var isAsking = false
    /// Makes the row of an action that is short, or that can't be stopped.
    ///
    /// - Parameters:
    ///   - title: What the row says.
    ///   - id: The row's identifier for UI tests, such as `menu.export`. The button to try again is `<id>.retry`,
    ///     and the one that answers the question is `<id>.confirm`.
    ///   - role: `.destructive` for an action that destroys something.
    ///   - running: What the row says while the action runs. The title, when the app gives none.
    ///   - done: What it says when the action has finished. The title, when the app gives none.
    ///   - failed: The heading over the error's words when the action has thrown. The title, when the app gives
    ///     none.
    ///   - ask: Asked when the row is pressed, so that the question says what is true then. Nil from it, and the
    ///     action runs without asking.
    ///   - onError: Asked when the action has thrown: what to say and what follows. Nil from it, or none given, and
    ///     the error's own words are said.
    ///   - action: What the row does.
    public init(
        _ title: LocalizedStringResource,
        id: String,
        role: ButtonRole? = nil,
        running: LocalizedStringResource? = nil,
        done: LocalizedStringResource? = nil,
        failed: LocalizedStringResource? = nil,
        ask: (@MainActor () -> Question?)? = nil,
        onError: (@MainActor (any Error) -> ActionFailure?)? = nil,
        action: @escaping @MainActor () async throws -> Void,
    ) {
        self.init(
            title: title, id: id, role: role, running: running, done: done, failed: failed, ask: ask,
            onError: onError, isLong: false,
        ) { _ in
            try await action()
            return .done
        }
    }

    /// Makes the row of a long action.
    ///
    /// The parameters are those of the short action's row, and `action` is handed its progress and says how it
    /// ended. The button that stops it is `<id>.stop` and the one that shares its file `<id>.share`. Over the app,
    /// when the menu is gone, they are `<id>.alert.share` and `<id>.alert.ok`.
    ///
    /// If the screen could lock by itself when the action began, an app that holds it on during the run for a reason
    /// of its own finds that undone once the action has ended.
    public init(
        _ title: LocalizedStringResource,
        id: String,
        role: ButtonRole? = nil,
        running: LocalizedStringResource? = nil,
        done: LocalizedStringResource? = nil,
        failed: LocalizedStringResource? = nil,
        ask: (@MainActor () -> Question?)? = nil,
        onError: (@MainActor (any Error) -> ActionFailure?)? = nil,
        action: @escaping @MainActor (ActionProgress) async throws -> ActionEnding,
    ) {
        self.init(
            title: title, id: id, role: role, running: running, done: done, failed: failed, ask: ask,
            onError: onError, isLong: true, work: action,
        )
    }

    private init(
        title: LocalizedStringResource,
        id: String,
        role: ButtonRole?,
        running: LocalizedStringResource?,
        done: LocalizedStringResource?,
        failed: LocalizedStringResource?,
        ask: (@MainActor () -> Question?)?,
        onError: (@MainActor (any Error) -> ActionFailure?)?,
        isLong: Bool,
        work: @escaping ActionWork,
    ) {
        self.title = title
        self.id = id
        self.role = role
        self.running = running
        self.done = done
        self.failed = failed
        self.ask = ask
        self.onError = onError
        self.isLong = isLong
        self.work = work
    }

    private var runs: ActionRuns {
        menuRuns ?? .outsideMenus
    }

    /// The row, as far as the action has got.
    public var body: some View {
        let run = runs[id]
        Group {
            switch run.phase {
            case .idle:
                button {
                    Text(title)
                }
            case .running:
                if isLong {
                    longRunning(run)
                } else {
                    LabeledContent {
                        ProgressView()
                    } label: {
                        Text(running ?? title)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier(id)
                }
            case let .done(ending, size):
                doneRow(run, ending, size)
            case let .failed(error, words):
                troubleRow(failed ?? title, words.map { Text($0) } ?? Text(verbatim: error.localizedDescription))
            case .interrupted:
                troubleRow(title, Text(Words.interrupted))
            }
        }
        // On whatever the row shows, with one state for all of it. An ending is judged as `endings` changes, by the
        // running row's frame (seen in a log): the frame of what comes after it follows as a move.
        .modifier(WhenRead(endings: run.endings) { runs.showed(run) })
        .confirmationDialog(
            Text(asked?.title ?? title),
            isPresented: $isAsking,
            titleVisibility: .visible,
            presenting: asked,
        ) { question in
            Button(role: role) {
                TrialLog.add("the question's button was pressed (\(id))")
                start()
            } label: {
                Text(question.confirm)
            }
            .accessibilityIdentifier("\(id).confirm")
        } message: { question in
            if let message = question.message {
                Text(message)
            }
        }
    }

    private func button(@ViewBuilder label: () -> some View) -> some View {
        Button(role: role, action: press, label: label)
            .accessibilityIdentifier(id)
    }

    private func press() {
        if let question = ask?() {
            asked = question
            isAsking = true
        } else {
            start()
        }
    }

    private func start() {
        // Only what is needed to say the ending is kept by the run: the row may be long gone by then.
        let runs = runs, id = id, isLong = isLong
        let done = done ?? title, failed = failed ?? title
        let run = runs[id]
        run.start(awake: isLong ? .screen : nil, work, onError: onError) { phase, failure in
            await runs.ended(run, phase, failure, sayingAll: isLong) {
                guard let ending = Ending(phase, done: done, failed: failed, id: id) else { return }
                ending.say {
                    // With the menu gone, that the file is gone is said over the app too.
                    if let file = ending.file, run.share(file),
                       let gone = Ending(run.phase, done: done, failed: failed, id: id) {
                        gone.say {}
                    }
                }
            }
        }
    }
}

/// How the row looks while its action runs and once it has ended.
extension ActionRow {
    private func longRunning(_ run: ActionRun) -> some View {
        VStack(alignment: .leading) {
            LabeledContent {
                Button {
                    run.stop()
                } label: {
                    Label {
                        Text(Words.stop)
                    } icon: {
                        Image(systemName: "stop.fill")
                    }
                    .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.bordered)
                .disabled(run.isStopping)
                .accessibilityIdentifier("\(id).stop")
            } label: {
                VStack(alignment: .leading) {
                    Text(running ?? title)
                    if let detail = run.progress.detail {
                        smaller(Text(detail))
                            .monospacedDigit()
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(id)
            }
            if let fraction = run.progress.fraction {
                ProgressView(value: fraction)
                    .accessibilityLabel(Text(running ?? title))
                    .accessibilityIdentifier("\(id).progress")
            } else {
                ProgressView()
                    .accessibilityIdentifier("\(id).progress")
            }
        }
    }

    @ViewBuilder
    private func doneRow(_ run: ActionRun, _ ending: ActionEnding, _ size: Int?) -> some View {
        if let file = ending.file {
            LabeledContent {
                Button {
                    run.share(file)
                } label: {
                    Label {
                        Text(Words.share)
                    } icon: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("\(id).share")
            } label: {
                // Pressed, the action runs again, as in a done row with no file.
                Button(role: role, action: press) {
                    VStack(alignment: .leading) {
                        Text(done ?? title)
                        // VoiceOver reads each line without the marks that only lay it out.
                        smaller(Text(verbatim: Ending.line(of: file, size: size)))
                            .accessibilityLabel(Ending.line(of: file, size: size, isRightToLeft: false))
                        if !ending.missing.isEmpty {
                            smaller(Text(verbatim: Ending.lines(of: ending.missing)))
                                .accessibilityLabel(Ending.lines(of: ending.missing, isRightToLeft: false))
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(id)
            }
        } else {
            button {
                LabeledContent {
                    Image(systemName: "checkmark")
                        .accessibilityLabel(Text(Words.done))
                } label: {
                    Text(done ?? title)
                    if !ending.missing.isEmpty {
                        Text(verbatim: Ending.lines(of: ending.missing))
                            .accessibilityLabel(Ending.lines(of: ending.missing, isRightToLeft: false))
                    }
                }
            }
        }
    }

    private func troubleRow(_ heading: LocalizedStringResource, _ words: Text) -> some View {
        LabeledContent {
            Button(action: press) {
                Text(Words.tryAgain)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("\(id).retry")
        } label: {
            Text(heading)
                .foregroundStyle(.red)
                .accessibilityIdentifier(id)
            words
        }
    }

    private func smaller(_ text: Text) -> some View {
        text
            .font(.subheadline)
            .foregroundStyle(Color.secondary)
    }
}

extension EnvironmentValues {
    /// The runs of the menu the rows are in: the menu's view sets it.
    @Entry var actionRuns: ActionRuns?
}
