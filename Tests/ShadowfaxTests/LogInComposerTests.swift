import Foundation
import Shadowfax
@testable import ShadowfaxDiagnostics
@testable import ShadowfaxReports
import Synchronization
import Testing

/// The log's part in the composer, as it is: what the composer itself does is in its own tests.
@MainActor
struct LogInComposerTests {
    private let folder = URL.temporaryDirectory.appending(path: "shadowfax-test-\(UUID().uuidString)")

    /// A composer with the log, and with a part `behind` it where one is asked for.
    private func composer(_ reader: LogReader, behind: String? = nil) throws -> Composer {
        try Composer(
            words: "a line",
            collect: { draft in
                var draft = draft
                Logs(reader: reader).collect(into: &draft)
                if let behind {
                    draft.add(behind) { "made" }
                }
                return draft
            },
            in: folder,
            deliver: { _ in true },
        )
    }

    /// A reading that waits until it is let go, as the system's store does while it opens: a cancel doesn't end it.
    private func held(_ gate: DispatchSemaphore) -> LogReader {
        LogReader(lines: { _ in
            _ = gate.wait(timeout: .now() + 30)
            return AnySequence([line("one")])
        })
    }

    /// A log with no end, which counts how far it was read.
    private func endless(_ read: Counted) -> LogReader {
        LogReader(lines: { _ in
            AnySequence(sequence(first: 0) { $0 + 1 }.lazy.map { place in
                read.lines.withLock { $0 = place }
                return line("again")
            })
        })
    }

    /// Whether nothing is read any more, a moment after it was asked to stop.
    private func stopped(_ read: Counted) async throws -> Bool {
        try await Task.sleep(for: .milliseconds(100))
        let lines = read.lines.withLock(\.self)
        try await Task.sleep(for: .milliseconds(100))
        return read.lines.withLock(\.self) == lines
    }

    @Test func `while the log is read its part is there and says so, and Send waits for it`() async throws {
        let gate = DispatchSemaphore(value: 0)
        let composer = try composer(held(gate))
        defer { composer.close() }

        #expect(composer.parts.map(\.title) == ["Log"])
        #expect(composer.isMaking && !composer.canSend)
        #expect(await soon { composer.isReading })
        #expect(!composer.canSend)

        gate.signal()
        #expect(await soon { composer.canSend })
        #expect(composer.parts.first?.state.made?.kind == .text)
    }

    @Test func `removing the part while the store opens lets Send go, and what is behind it is made`() async throws {
        let gate = DispatchSemaphore(value: 0)
        defer { gate.signal() }
        let composer = try composer(held(gate), behind: "After")
        defer { composer.close() }
        #expect(await soon { composer.isReading })

        try composer.remove(#require(composer.parts.first).id)

        #expect(await soon { composer.canSend })
        #expect(composer.parts.map(\.title) == ["After"])
        #expect(composer.parts.first?.state.made != nil)
    }

    @Test func `removing the part stops the reading`() async throws {
        let read = Counted()
        let composer = try composer(endless(read))
        defer { composer.close() }
        #expect(await soon { read.lines.withLock(\.self) > 100 })

        try composer.remove(#require(composer.parts.first).id)

        #expect(try await stopped(read))
        #expect(composer.parts.isEmpty && composer.canSend)
    }

    @Test func `closing the composer stops the reading`() async throws {
        let read = Counted()
        let composer = try composer(endless(read))
        #expect(await soon { read.lines.withLock(\.self) > 100 })

        composer.close()

        #expect(try await stopped(read))
    }

    @Test func `a log that can't be read is a part that says so, and is not left out quietly`() async throws {
        let composer = try composer(LogReader(lines: { _ in throw Unreadable() }))
        defer { composer.close() }

        await composer.making?.value

        #expect(composer.parts.map(\.title) == ["Log"])
        #expect(composer.parts.first?.state.isFailed == true)
    }
}

/// How far a log was read.
private final class Counted: Sendable {
    let lines = Mutex(0)
}

private extension Composer {
    /// Whether its first part is being made.
    var isReading: Bool {
        if case .making = parts.first?.state {
            true
        } else {
            false
        }
    }
}
