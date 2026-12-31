import Observation
import SwiftUI

/// A row that does something and shows how it went: running, done, or failed with the error's own words and a
/// button to try again.
///
/// ```swift
/// ActionRow("Export trips", id: "menu.export") {
///     try await Trips.export()
/// }
/// ```
///
/// The action's task is cancelled when the row is taken away: the menu closes, the person goes back from a screen
/// that holds the row, or an `if` around it turns false. An action that looks for cancellation stops there, and one
/// that doesn't runs to its end. One that hides its own row as its first step so cancels itself, and no ending is
/// shown.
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
        ///   - confirm: The button that goes on. No button that says no is shown with it: a tap beside the question
        ///     puts it away.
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
    private let action: @MainActor () async throws -> Void

    @State private var run = ActionRun()
    @State private var asked: Question?
    @State private var isAsking = false

    /// Makes the row.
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
    ///   - action: What the row does.
    public init(
        _ title: LocalizedStringResource,
        id: String,
        role: ButtonRole? = nil,
        running: LocalizedStringResource? = nil,
        done: LocalizedStringResource? = nil,
        failed: LocalizedStringResource? = nil,
        ask: (@MainActor () -> Question?)? = nil,
        action: @escaping @MainActor () async throws -> Void,
    ) {
        self.title = title
        self.id = id
        self.role = role
        self.running = running
        self.done = done
        self.failed = failed
        self.ask = ask
        self.action = action
    }

    /// The row, as far as the action has got.
    public var body: some View {
        Group {
            switch run.phase {
            case .idle:
                button {
                    Text(title)
                }
            case .done:
                button {
                    LabeledContent {
                        Image(systemName: "checkmark")
                            .accessibilityLabel(Text(Words.done))
                    } label: {
                        Text(done ?? title)
                    }
                }
            case .running:
                LabeledContent {
                    ProgressView()
                } label: {
                    Text(running ?? title)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(id)
            case let .failed(error):
                LabeledContent {
                    Button(action: press) {
                        Text(Words.tryAgain)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("\(id).retry")
                } label: {
                    Text(failed ?? title)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier(id)
                    Text(verbatim: error.localizedDescription)
                }
            }
        }
        .confirmationDialog(
            Text(asked?.title ?? title),
            isPresented: $isAsking,
            titleVisibility: .visible,
            presenting: asked,
        ) { question in
            Button(role: role) {
                run.start(action)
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
            run.start(action)
        }
    }
}

/// How far a row's action has got. The row alone holds it, so it goes when the row does, and the task with it.
@Observable
@MainActor
final class ActionRun {
    enum Phase {
        case idle
        case running
        case done
        case failed(any Error)
    }

    private(set) var phase = Phase.idle
    @ObservationIgnored private var task: Task<Void, Never>?

    func start(_ action: @escaping @MainActor () async throws -> Void) {
        phase = .running
        // Weakly: the task must not hold what cancels it.
        task = Task { [weak self] in
            do {
                try await action()
                self?.phase = .done
            } catch {
                self?.phase = .failed(error)
            }
        }
    }

    deinit {
        task?.cancel()
    }
}
