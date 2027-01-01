import Foundation
import os
import OSLog
@testable import ShadowfaxDiagnostics
import Testing

/// The store of this very process, as an iPhone's app reads its own. One at a time: each writes many lines.
@Suite(.serialized)
struct LogStoreTests {
    /// What the system masks as private is not asked about here: whether it does is the system's choice for a process,
    /// and in the tests' own it shows it. The reader takes each message as the store gives it.
    @Test func `ten thousand lines are read from the system's store, the newest of them, with their level`()
        async throws {
        let mark = UUID().uuidString
        let logger = Logger(subsystem: "shadowfax.test", category: mark)
        for number in 0 ..< 10000 {
            logger.notice("line \(number, privacy: .public)")
        }
        logger.error("the last")
        let reader = LogReader(trim: { $0.category == mark ? $0.message : nil })

        let start = ContinuousClock.now
        let read = try await reader.read().lines
        let took = ContinuousClock.now - start

        // The number is for the task's report, and is not judged here: a busy runner would decide it.
        print("10,000 lines were read from the log's store in \(took)")
        #expect(read.count == LogReader.limit)
        #expect(read.prefix(2).map(\.message) == ["the last", "line 9999"])
        #expect(read.prefix(2).map(\.level) == [.error, .notice])
        // The store was seen to hand some of these over twice.
        #expect(Set(read.map(\.message)).count == read.count)
    }

    @Test func `the store leaves out Apple's where they aren't wanted, and keeps a line with no subsystem`() throws {
        let mark = UUID().uuidString
        Logger(subsystem: "shadowfax.test", category: mark).notice("the app's")
        Logger(subsystem: "com.apple.shadowfax-test", category: mark).notice("as Apple's")
        os_log("no subsystem %{public}@", mark)

        func messages(ownOnly: Bool) throws -> [String] {
            try LogReader.system(ownOnly: ownOnly)
                .filter { $0.category == mark || $0.message.hasSuffix(mark) }
                .map(\.message)
        }

        #expect(try messages(ownOnly: false) == ["the app's", "as Apple's", "no subsystem \(mark)"])
        #expect(try messages(ownOnly: true) == ["the app's", "no subsystem \(mark)"])
    }
}
