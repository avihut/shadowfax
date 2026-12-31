import Foundation
@testable import Shadowfax
import Testing

/// A folder of the test's own, which is not there yet.
@MainActor
func emptyKept() -> Kept {
    Kept(folder: FileManager.default.temporaryDirectory.appending(path: "kept-\(UUID().uuidString)/Shadowfax"))
}

@MainActor
struct KeptTests {
    private let kept = emptyKept()

    @Test func `nothing is kept, and nothing written, until something is`() {
        #expect(kept.value(for: "running") == nil)
        #expect(!FileManager.default.fileExists(atPath: kept.folder.path(percentEncoded: false)))
    }

    @Test func `each key is kept beside the others, and forgotten alone`() {
        kept.set(["menu.export"], for: "running")
        kept.set(["slow": true], for: "switches")

        #expect(kept.value(for: "running") as? [String] == ["menu.export"])
        #expect(kept.value(for: "switches") as? [String: Bool] == ["slow": true])

        kept.set(nil, for: "running")

        #expect(kept.value(for: "running") == nil)
        #expect(kept.value(for: "switches") as? [String: Bool] == ["slow": true])
    }

    @Test func `the folder stays out of backups`() throws {
        kept.set(1, for: "one")

        // Asked of a new URL: one that was used to set the value answers from what it holds.
        let folder = URL(filePath: kept.folder.path(percentEncoded: false))
        #expect(try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    @Test(arguments: ["", "not JSON", "[1, 2]", "{\"running\":"])
    func `a file that can't be read counts as empty, and can be written over`(contents: String) throws {
        try FileManager.default.createDirectory(at: kept.folder, withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: kept.file)

        #expect(kept.value(for: "running") == nil)
        kept.set(["a"], for: "running")

        #expect(kept.value(for: "running") as? [String] == ["a"])
    }

    @Test func `what JSON can't hold is not kept, and leaves the rest`() {
        kept.set("here", for: "one")

        kept.set(Date(), for: "two")

        #expect(kept.value(for: "two") == nil)
        #expect(kept.value(for: "one") as? String == "here")
    }
}
