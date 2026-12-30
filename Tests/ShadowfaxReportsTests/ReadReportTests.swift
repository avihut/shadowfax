import Foundation
import Testing

/// An archive made by hand, the way a stranger could make one.
private struct Stranger {
    let scratch: URL
    let folder: URL

    init() throws {
        scratch = try scratchFolder()
        folder = scratch.appending(path: "report-x")
        try FileManager.default.createDirectory(at: folder.appending(path: "parts"), withIntermediateDirectories: true)
        try write("summary.txt", "A summary\n")
        try write("parts/1-text.txt", "words")
    }

    func write(_ path: String, _ text: String) throws {
        try Data(text.utf8).write(to: folder.appending(path: path))
    }

    func list(_ parts: String, more: String = "", format: Int = 1) throws {
        try write("report.json", """
        {"format": \(format), "created": "2026-12-31T09:41:05Z", "message": "m", "parts": [\(parts)]\(more)}
        """)
    }

    /// Zips the folder, links kept as links, and reads it.
    func read() throws -> (code: Int32, output: String) {
        let zip = scratch.appending(path: "r.zip")
        try? FileManager.default.removeItem(at: zip)
        let made = try run(URL(filePath: "/usr/bin/zip"), ["-qry", zip.path, "report-x"], in: scratch)
        try #require(made.code == 0, "\(made.output)")
        return try run(readReport, [zip.path])
    }

    func end() {
        try? FileManager.default.removeItem(at: scratch)
    }
}

private func part(_ file: String, title: String = "Note", kind: String = "text") -> String {
    #"{"title": "\#(title)", "kind": "\#(kind)", "file": "\#(file)", "size": 5}"#
}

struct ReadReportTests {
    @Test func `it prints a report another writer made, with fields it doesn't know`() throws {
        let stranger = try Stranger()
        defer { stranger.end() }
        try stranger.list(
            part("parts/1-text.txt", kind: "hologram"), more: #", "later": {"field": 1}"#,
        )

        let read = try stranger.read()

        #expect(read.code == 0, "\(read.output)")
        #expect(read.output.contains("1. Note"))
        #expect(read.output.contains("hologram, 5 bytes: parts/1-text.txt"))
    }

    @Test(arguments: [
        "../outside.txt", "parts/../../outside.txt", "/etc/hosts", "parts/..", "parts/.", "parts/a/b", "parts/",
        "report.json", "parts\\\\1-text.txt",
    ])
    func `a list that points outside the parts folder is refused`(file: String) throws {
        let stranger = try Stranger()
        defer { stranger.end() }
        try stranger.list(part(file))

        let read = try stranger.read()

        #expect(read.code == 1)
        #expect(read.output.contains("points outside the report's parts folder"), "\(read.output)")
        #expect(!read.output.contains("A summary"))
    }

    @Test func `a part that is a link is refused`() throws {
        let stranger = try Stranger()
        defer { stranger.end() }
        try FileManager.default.createSymbolicLink(
            atPath: stranger.folder.appending(path: "parts/2-values.json").path, withDestinationPath: "/etc/hosts",
        )
        try stranger.list(part("parts/2-values.json", kind: "values"))

        let read = try stranger.read()

        #expect(read.code == 1)
        #expect(read.output.contains("is a link"), "\(read.output)")
        #expect(!read.output.contains("localhost"))
    }

    @Test(arguments: [
        ("{\"title\": \"t\"}", 1, "broken"),
        ("\"not a part\"", 1, "broken"),
        (
            #"{"title": "t", "kind": "text", "file": "parts/9-gone.txt", "size": 1}"#,
            1,
            "has no report-x/parts/9-gone.txt",
        ),
        (
            #"{"title": "t", "kind": "text", "file": "parts/1-text.txt", "size": 5}, "#
                + #"{"title": "u", "kind": "text", "file": "parts/1-text.txt", "size": 5}"#,
            1,
            "names parts/1-text.txt twice",
        ),
        ("", 2, "format 2: this reader knows format 1"),
    ])
    func `a broken list gets a clear message`(parts: String, format: Int, message: String) throws {
        let stranger = try Stranger()
        defer { stranger.end() }
        try stranger.list(parts, format: format)

        let read = try stranger.read()

        #expect(read.code == 1)
        #expect(read.output.contains(message), "\(read.output)")
    }

    @Test func `a title can't drive the terminal`() throws {
        let stranger = try Stranger()
        defer { stranger.end() }
        try stranger.list(part("parts/1-text.txt", title: #"\u001b]0;owned\u0007\u202eevil\nsecond \ud800"#))

        let read = try stranger.read()

        #expect(read.code == 0, "\(read.output)")
        #expect(read.output.contains("1. ]0;ownedevil second"))
        #expect(!read.output.unicodeScalars.contains { $0 == "\u{1B}" || $0 == "\u{7}" || $0 == "\u{202E}" })
    }

    @Test(arguments: [Data(), Data("not a zip".utf8), Data([0x50, 0x4B, 0x03, 0x04, 0, 0, 0, 0])])
    func `what isn't a zip is refused and nothing is written`(content: Data) throws {
        let scratch = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: scratch) }
        try content.write(to: scratch.appending(path: "r.zip"))

        let read = try run(readReport, ["r.zip"], in: scratch)

        #expect(read.code == 1)
        #expect(read.output.hasPrefix("read-report: r.zip: "), "\(read.output)")
        #expect(!read.output.contains("Traceback"))
        #expect(files(under: scratch) == ["r.zip"])
    }

    @Test func `a zip that holds no report, and a file that isn't there, are refused`() throws {
        let stranger = try Stranger()
        defer { stranger.end() }

        let empty = try stranger.read()
        let absent = try run(readReport, ["nowhere.zip"], in: stranger.scratch)

        #expect(empty.code == 1)
        #expect(empty.output.contains("it needs one report.json"), "\(empty.output)")
        #expect(absent.code == 1)
        #expect(absent.output.contains("can't open it"), "\(absent.output)")
    }
}
