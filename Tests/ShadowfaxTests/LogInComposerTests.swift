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

    private func composer(_ reader: LogReader) throws -> Composer {
        try Composer(
            words: "a line",
            collect: { draft in
                var draft = draft
                Logs(reader: reader).collect(into: &draft)
                return draft
            },
            in: folder,
            deliver: { _ in true },
        )
    }

    /// A reading that waits until it is let go.
    private func held(_ gate: DispatchSemaphore) -> LogReader {
        LogReader(lines: {
            _ = gate.wait(timeout: .now() + 30)
            return AnySequence([line("one")])
        })
    }

    @Test func `while the log is read its part is there and says so, and Send waits for it`() async throws {
        let gate = DispatchSemaphore(value: 0)
        let composer = try composer(held(gate))
        defer { composer.close() }

        #expect(composer.parts.map(\.title) == ["Log since this launch"])
        #expect(composer.isMaking && !composer.canSend)
        #expect(await soon {
            if case .making = composer.parts.first?.state {
                true
            } else {
                false
            }
        })
        #expect(!composer.canSend)

        gate.signal()
        #expect(await soon { composer.canSend })
        #expect(composer.parts.first?.state.made?.kind == .text)
    }

    @Test func `removing the part that is being read lets Send go`() async throws {
        let gate = DispatchSemaphore(value: 0)
        defer { gate.signal() }
        let composer = try composer(held(gate))
        defer { composer.close() }
        #expect(await soon {
            if case .making = composer.parts.first?.state {
                true
            } else {
                false
            }
        })

        try composer.remove(#require(composer.parts.first).id)

        #expect(composer.parts.isEmpty && composer.canSend)
    }

    @Test func `a log that can't be read is a part that says so, and is not left out quietly`() async throws {
        let composer = try composer(LogReader(lines: { throw Unreadable() }))
        defer { composer.close() }

        await composer.making?.value

        #expect(composer.parts.map(\.title) == ["Log since this launch"])
        #expect(composer.parts.first?.state.isFailed == true)
    }

    @Test func `closing the composer stops the reading`() async throws {
        let lines = Mutex(0)
        let composer = try composer(LogReader(lines: {
            AnySequence(sequence(first: 0) { $0 + 1 }.lazy.map { place in
                lines.withLock { $0 = place }
                return line("again")
            })
        }))
        #expect(await soon { lines.withLock(\.self) > 100 })

        composer.close()
        await composer.making?.value
        let stopped = lines.withLock(\.self)
        try await Task.sleep(for: .milliseconds(100))

        #expect(lines.withLock(\.self) == stopped)
    }
}
