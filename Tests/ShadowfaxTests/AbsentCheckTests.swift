#if os(macOS)
    import Foundation
    import Testing

    private let check = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "tools/absent.sh")

    /// The one sentence of the package's that the check looks for, whole, with the apostrophe the package writes.
    private let sentence = "This build opens the menu, and the app hasn’t put anything in it."

    private func run(_ tool: String, _ arguments: [String]) throws -> (code: Int32, output: String) {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = try pipe.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        return (process.terminationStatus, String(bytes: output, encoding: .utf8) ?? "")
    }

    /// An app made by hand, with a real binary, in a folder of its own.
    private struct FakeApp {
        let scratch: URL
        let app: URL

        init(_ source: String = "int main(void) { return 0; }", linking: [String] = []) throws {
            scratch = URL.temporaryDirectory.appending(path: "shadowfax-absent-\(UUID().uuidString)")
            app = scratch.appending(path: "Fake.app")
            try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
            try plist(["CFBundleExecutable": "Fake"], at: "Info.plist")
            try compile(source, to: app.appending(path: "Fake"), linking)
        }

        func compile(_ source: String, to binary: URL, _ more: [String]) throws {
            let file = scratch.appending(path: "\(binary.lastPathComponent).c")
            try Data(source.utf8).write(to: file)
            let made = try run("/usr/bin/xcrun", ["clang", "-o", binary.path, file.path] + more)
            try #require(made.code == 0, "\(made.output)")
        }

        func write(_ text: String, at path: String) throws {
            let file = app.appending(path: path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
            )
            try Data(text.utf8).write(to: file)
        }

        func plist(_ values: [String: String], at path: String) throws {
            let data = try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
            try data.write(to: app.appending(path: path))
        }

        func read(_ path: URL? = nil, _ options: [String] = []) throws -> (code: Int32, output: String) {
            try run("/bin/bash", [check.path] + options + [(path ?? app).path])
        }

        func end() {
            try? FileManager.default.removeItem(at: scratch)
        }
    }

    struct AbsentCheckTests {
        @Test func `an app without the package is absent, and the check says what it read`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            try fake.write("a shadow, a fax and a debug menu", at: "Words.txt")
            try fake.plist(["menu.close": "No rows yet"], at: "Own.strings")

            let read = try fake.read()

            #expect(read.code == 0, "\(read.output)")
            #expect(read.output.contains("nothing of Shadowfax is in this app"))
            #expect(read.output.contains("binaries 1 (libraries 1"), "\(read.output)")
        }

        @Test func `a symbol of the package's in the app is found`() throws {
            let fake = try FakeApp("int ShadowfaxOpens(void) { return 1; } int main(void) { return 0; }")
            defer { fake.end() }

            let read = try fake.read()

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("symbol  Fake: _ShadowfaxOpens"), "\(read.output)")
        }

        @Test func `a name left in the strings of a stripped app is found`() throws {
            let fake = try FakeApp("""
            #include <stdio.h>
            int main(void) { puts("ShadowfaxReports/Composer.swift"); return 0; }
            """)
            defer { fake.end() }
            let stripped = try run("/usr/bin/xcrun", ["strip", fake.app.appending(path: "Fake").path])
            try #require(stripped.code == 0, "\(stripped.output)")

            let read = try fake.read()

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("string  Fake: ShadowfaxReports/Composer.swift"), "\(read.output)")
            #expect(!read.output.contains("symbol "), "\(read.output)")
        }

        @Test func `the package's sentence in a binary is found`() throws {
            let fake = try FakeApp("""
            #include <stdio.h>
            int main(void) { puts("\(sentence)"); return 0; }
            """)
            defer { fake.end() }

            let read = try fake.read()

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("string  Fake: This build opens the menu"), "\(read.output)")
        }

        @Test func `a library of the package's that the app links is found`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            let frameworks = fake.app.appending(path: "Frameworks")
            try FileManager.default.createDirectory(at: frameworks, withIntermediateDirectories: true)
            let library = frameworks.appending(path: "libShadowfax.dylib")
            try fake.compile("int opens(void) { return 1; }", to: library, [
                "-dynamiclib", "-install_name", "@rpath/libShadowfax.dylib",
            ])
            try fake.compile(
                "int opens(void); int main(void) { return opens(); }",
                to: fake.app.appending(path: "Fake"),
                [library.path],
            )

            let read = try fake.read()

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("links  Fake: @rpath/libShadowfax.dylib"), "\(read.output)")
            #expect(read.output.contains("file  Frameworks/libShadowfax.dylib"), "\(read.output)")
        }

        @Test func `the package's resource bundle is found, with no code of it in the app`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            try fake.write("", at: "Shadowfax_Shadowfax.bundle/en.lproj/Localizable.strings")

            let read = try fake.read()

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("file  Shadowfax_Shadowfax.bundle\n"), "\(read.output)")
        }

        @Test func `a table of the app's own words for the package, left in a store app, is found`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            try fake.write("", at: "en.lproj/Shadowfax.strings")

            let read = try fake.read()

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("file  en.lproj/Shadowfax.strings"), "\(read.output)")
        }

        @Test func `the package's words in a compiled string table are found, under any file name`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            // A binary property list keeps this one as UTF-16, where a search of the file's bytes finds nothing.
            try fake.plist(["empty": sentence], at: "Other.strings")

            let read = try fake.read()

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("inside  Other.strings"), "\(read.output)")
        }

        @Test func `an archive is read through to its app`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            try fake.write("", at: "PlugIns/Widget.appex/Shadowfax_Shadowfax.bundle/words")
            let archive = fake.scratch.appending(path: "Fake.xcarchive")
            let applications = archive.appending(path: "Products/Applications")
            try FileManager.default.createDirectory(at: applications, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: fake.app, to: applications.appending(path: "Fake.app"))

            let read = try fake.read(archive)

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("PlugIns/Widget.appex/Shadowfax_Shadowfax.bundle"), "\(read.output)")
        }

        @Test(arguments: ["Nowhere.app", "Empty.app", "Empty.xcarchive", "NoBinary.app", "Fake.app/Info.plist", "."])
        func `what can't be read as an app fails, and is never called absent`(path: String) throws {
            let fake = try FakeApp()
            defer { fake.end() }
            for folder in ["Empty.app", "Empty.xcarchive", "NoBinary.app"] {
                try FileManager.default.createDirectory(
                    at: fake.scratch.appending(path: folder), withIntermediateDirectories: true,
                )
            }
            try FileManager.default.copyItem(
                at: fake.app.appending(path: "Info.plist"), to: fake.scratch.appending(path: "NoBinary.app/Info.plist"),
            )

            let read = try fake.read(fake.scratch.appending(path: path))

            #expect(read.code == 2, "\(read.output)")
            #expect(!read.output.contains("nothing of Shadowfax"))
        }

        @Test(arguments: ["Fake", "Words.txt", "Folder"])
        func `a part of the app that can't be opened fails, and is never called absent`(closed: String) throws {
            let fake = try FakeApp()
            try fake.write("words", at: "Words.txt")
            try fake.write("words", at: "Folder/Words.txt")
            let part = fake.app.appending(path: closed).path
            defer {
                try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: part)
                fake.end()
            }
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: part)

            let read = try fake.read()

            #expect(read.code == 2, "\(read.output)")
            #expect(!read.output.contains("nothing of Shadowfax"))
        }

        @Test(arguments: [
            "grep", "strings", "nm", "otool", "sed", "awk", "comm", "od", "tr", "sort", "plutil", "find", "mktemp",
        ])
        func `a tool that fails ends the check, and the app is never called absent`(tool: String) throws {
            let fake = try FakeApp("""
            #include <stdio.h>
            int main(void) { puts("\(sentence)"); return 0; }
            """)
            defer { fake.end() }
            // A compiled table, for the tool that reads one.
            try fake.plist(["key": "value"], at: "Own.strings")
            // grep's 1 means "no match", so its failure is a 2. Every other tool fails with 1.
            let broken = fake.scratch.appending(path: tool)
            try Data("#!/bin/sh\nexit \(tool == "grep" ? 2 : 1)\n".utf8).write(to: broken)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: broken.path)
            // The check takes only the system's tools, so a copy of it is pointed at the broken one.
            var script = try String(contentsOf: check, encoding: .utf8)
            for (system, instead) in [
                ("export PATH=/usr/bin", "export PATH=\(fake.scratch.path):/usr/bin"),
                ("/usr/bin/grep", fake.scratch.appending(path: "grep").path),
            ] {
                try #require(script.contains(system))
                script = script.replacingOccurrences(of: system, with: instead)
            }
            if tool != "grep" {
                try FileManager.default.createSymbolicLink(
                    atPath: fake.scratch.appending(path: "grep").path, withDestinationPath: "/usr/bin/grep",
                )
            }
            let copy = fake.scratch.appending(path: "absent.sh")
            try Data(script.utf8).write(to: copy)

            let read = try run("/bin/bash", [copy.path, fake.app.path])

            #expect(read.code == 2, "\(read.output)")
            #expect(!read.output.contains("nothing of Shadowfax"))
        }

        @Test func `a grep of somebody's own, first in the path, is not used`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            try fake.write("Shadowfax", at: "Words.txt")
            let other = fake.scratch.appending(path: "grep")
            try Data("#!/bin/sh\nexit 1\n".utf8).write(to: other)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: other.path)

            let read = try run(
                "/usr/bin/env", ["PATH=\(fake.scratch.path):/usr/bin:/bin", "/bin/bash", check.path, fake.app.path],
            )

            #expect(read.code == 1, "\(read.output)")
        }

        /// Symbols spelled as Swift spells a type of the core's and one of Reports'.
        private let coreSymbol = "$s9Shadowfax5ShakeVMn"
        private let reportsSymbol = "$s16ShadowfaxReports13ReportArchiveVMn"

        /// A store build that holds the core and Reports on purpose: a symbol of each, the sentence, and the app's
        /// own table for the words.
        private func holdingTwoParts() throws -> FakeApp {
            let fake = try FakeApp("""
            #include <stdio.h>
            int core(void) __asm__("_\(coreSymbol)");
            int reports(void) __asm__("_\(reportsSymbol)");
            int core(void) { return 1; }
            int reports(void) { return 2; }
            int main(void) { puts("\(sentence)"); puts("ShadowfaxReports/Composer.swift"); return 0; }
            """)
            try fake.write("", at: "en.lproj/Shadowfax.strings")
            return fake
        }

        @Test func `the parts a store build may hold don't count against it`() throws {
            let fake = try holdingTwoParts()
            defer { fake.end() }

            let read = try fake.read(nil, ["--may-hold", "Shadowfax", "--may-hold", "ShadowfaxReports"])

            #expect(read.code == 0, "\(read.output)")
            #expect(read.output.contains("beyond: Shadowfax ShadowfaxReports"), "\(read.output)")
        }

        @Test func `with one part named, what is of another is still found`() throws {
            let fake = try holdingTwoParts()
            defer { fake.end() }

            let read = try fake.read(nil, ["--may-hold", "Shadowfax"])

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("symbol  Fake: _\(reportsSymbol)"), "\(read.output)")
            #expect(read.output.contains("string  Fake: ShadowfaxReports/Composer.swift"), "\(read.output)")
            #expect(!read.output.contains(coreSymbol), "\(read.output)")
            #expect(!read.output.contains("This build opens the menu"), "\(read.output)")
            #expect(!read.output.contains("Shadowfax.strings"), "\(read.output)")
        }

        @Test func `the core's sentence and files are the core's, which Reports alone doesn't cover`() throws {
            let fake = try holdingTwoParts()
            defer { fake.end() }

            let read = try fake.read(nil, ["--may-hold", "ShadowfaxReports"])

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains(coreSymbol), "\(read.output)")
            #expect(read.output.contains("This build opens the menu"), "\(read.output)")
            #expect(read.output.contains("file  en.lproj/Shadowfax.strings"), "\(read.output)")
        }

        @Test func `a Swift name that hides a part behind another's is read as that part's`() throws {
            // How Swift writes a function that an extension in ShadowfaxReports adds to a type of the core's: the
            // second name is spelled with a piece of the first.
            let fake = try FakeApp("""
            int f(void) __asm__("_$s9Shadowfax11ReportDraftV0A7ReportsE4sendyyF");
            int f(void) { return 1; } int main(void) { return 0; }
            """)
            defer { fake.end() }

            let read = try fake.read(nil, ["--may-hold", "Shadowfax"])

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("0A7ReportsE4send"), "\(read.output)")
        }

        @Test func `what counts is found however much of what is held comes before it`() throws {
            // Eight symbols of a part the app holds, more than the check lists, all sorting before the one that counts.
            let held = "ABCDEFGH".map { "int ShadowfaxHeld\($0)(void) { return 0; }" }.joined(separator: " ")
            let fake = try FakeApp("\(held) int ShadowfaxReportsZ(void) { return 0; } int main(void) { return 0; }")
            defer { fake.end() }

            let read = try fake.read(nil, "ABCDEFGH".flatMap { ["--may-hold", "ShadowfaxHeld\($0)"] })

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("_ShadowfaxReportsZ"), "\(read.output)")
        }

        @Test(arguments: [["--may-hold"], ["--may-hold", "Reports"], ["--may-hold", "Shadowfax Reports"]])
        func `a part that isn't a product's name fails, and is never called absent`(options: [String]) throws {
            let fake = try FakeApp()
            defer { fake.end() }

            let read = try run("/bin/bash", [check.path] + options + [fake.app.path])

            #expect(read.code == 2, "\(read.output)")
            #expect(!read.output.contains("nothing of Shadowfax"))
        }

        @Test func `an executable that isn't a binary fails`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            try fake.write("#!/bin/sh\n", at: "Fake")

            let read = try fake.read()

            #expect(read.code == 2, "\(read.output)")
        }
    }
#endif
