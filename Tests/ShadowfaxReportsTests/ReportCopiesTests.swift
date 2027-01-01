import Foundation
import Shadowfax
@testable import ShadowfaxReports
import Testing

/// What the report's own copies are called where the reporter can see a name.
@MainActor
struct ReportCopiesTests {
    @Test func `a part whose copy is gone is named by its title, not by the package's file`() async throws {
        let scratch = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: scratch) }
        var draft = ReportDraft()
        draft.add("As captured", "some words")
        let assembly = try ReportAssembly(draft, in: scratch)
        await assembly.makeAttached()
        let lost = try #require(assembly.items[0].state.made).url
        try FileManager.default.removeItem(at: lost)

        let error = await #expect(throws: PartUnreadable.self) { try await assembly.archive(message: "m") }

        #expect(error?.localizedDescription == "“As captured” couldn’t be read.")
    }

    @Test func `the preview is handed a copy under the part's title, which goes with the part`() async throws {
        let scratch = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let source = scratch.appending(path: "store.sqlite")
        try Data("412 trips".utf8).write(to: source)
        var draft = ReportDraft()
        draft.add(".Trips: 3/4", source)
        draft.add("Notes.sqlite", source)
        draft.add(String(repeating: "👨‍👩‍👧‍👦", count: 40), source)
        let assembly = try ReportAssembly(draft, in: scratch.appending(path: "reports"))
        #expect(try assembly.titled(1) == nil) // not made yet
        await assembly.makeAttached()

        let copy = try #require(try assembly.titled(1))

        #expect(copy.lastPathComponent == "Trips- 3-4.sqlite")
        #expect(try Data(contentsOf: copy) == Data("412 trips".utf8))
        #expect(try assembly.titled(1) == copy)
        #expect(try assembly.titled(2)?.lastPathComponent == "Notes.sqlite")
        let long = try #require(try assembly.titled(3)).lastPathComponent
        #expect(long.utf8.count <= 255 && long.hasSuffix(".sqlite"))
        assembly.remove(1)
        #expect(!FileManager.default.fileExists(atPath: copy.path))
        assembly.discard()
        #expect(!FileManager.default.fileExists(atPath: assembly.folder.path))
    }
}
