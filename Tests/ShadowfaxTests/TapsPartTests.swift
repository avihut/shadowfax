#if os(macOS)
    import Foundation
    import Testing

    private let repo = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// What `tools/taps-part.sh` says for a part: its exit, the classes it runs alone, and those it leaves to the
    /// other parts.
    private struct Part {
        let code: Int32
        let only: [String]
        let skipped: [String]

        init(_ asked: String) throws {
            let said = try run("/bin/sh", [repo.appending(path: "tools/taps-part.sh").path, asked])
            func classes(after flag: String) -> [String] {
                said.output.split(separator: "\n").filter { $0.hasPrefix(flag) }
                    .map { String($0.dropFirst(flag.count)) }
            }
            code = said.code
            only = classes(after: "-only-testing:TrailLogTaps/")
            skipped = classes(after: "-skip-testing:TrailLogTaps/")
        }
    }

    struct TapsPartTests {
        /// So that no test class runs in none of the three jobs, and none in two.
        @Test func `the last part leaves out what the others run, and nothing else`() throws {
            let first = try Part("1/3"), second = try Part("2/3"), last = try Part("3/3")

            #expect(first.code == 0 && second.code == 0 && last.code == 0)
            #expect(!first.only.isEmpty && first.skipped.isEmpty)
            #expect(!second.only.isEmpty && second.skipped.isEmpty)
            #expect(last.skipped == first.only + second.only && last.only.isEmpty)
            #expect(Set(last.skipped).count == last.skipped.count)
        }

        @Test func `every class the list names is one the taps have`() throws {
            let folder = repo.appending(path: "Samples/TrailLog/Taps")
            let sources = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .map { try String(contentsOf: $0, encoding: .utf8) }.joined()

            for name in try Part("1/3").only + Part("2/3").only {
                #expect(sources.contains("final class \(name): XCTestCase"), "\(name)")
            }
        }

        @Test(arguments: ["8/9", "0/2", "3/2", "x/2", ""])
        func `a part that isn't there fails`(asked: String) throws {
            #expect(try Part(asked).code != 0)
        }
    }
#endif
