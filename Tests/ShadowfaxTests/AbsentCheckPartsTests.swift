#if os(macOS)
    import Testing

    /// `--may-hold`: the parts of the package a store build holds on purpose.
    struct AbsentCheckPartsTests {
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

        /// The shortened names a real build keeps among its strings, which no demangler reads.
        @Test func `a part's name is read to the length Swift writes before it, not into the letters after`() throws {
            let fake = try FakeApp("""
            #include <stdio.h>
            int main(void) {
                puts("7SwiftUI4ViewP9ShadowfaxE9debugMenuyQrA2DCF");
                puts("5Int329ShadowfaxE4sendyyF");
                puts("7SwiftUI4ViewP16ShadowfaxReportsE4sendyyF");
                return 0;
            }
            """)
            defer { fake.end() }

            let core = try fake.read(nil, ["--may-hold", "Shadowfax"])
            let both = try fake.read(nil, ["--may-hold", "Shadowfax", "--may-hold", "ShadowfaxReports"])

            #expect(core.code == 1, "\(core.output)")
            #expect(core.output.contains("16ShadowfaxReportsE4send"), "\(core.output)")
            #expect(!core.output.contains("9ShadowfaxE"), "\(core.output)")
            #expect(both.code == 0, "\(both.output)")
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

        /// A file that isn't a binary is shown a piece of a line at a time, and every name in it has to be whole.
        @Test func `two names on one line are both read whole, however far apart they stand`() throws {
            let fake = try FakeApp()
            defer { fake.end() }
            let distances = 12 ... 130
            for distance in distances {
                let gap = String(repeating: "-", count: distance - "Shadowfax".count)
                try fake.write("Shadowfax\(gap)ShadowfaxReports", at: "\(distance).txt")
            }

            let read = try fake.read(nil, ["--may-hold", "Shadowfax"])

            let lines = read.output.split(separator: "\n")
            let lost = distances.filter { distance in
                !lines.contains { $0.hasPrefix("  inside  \(distance).txt: ") && $0.hasSuffix("ShadowfaxReports") }
            }
            #expect(read.code == 1, "\(read.output)")
            #expect(lost.isEmpty, "not read whole at \(lost)")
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

            let read = try fake.read(nil, options)

            #expect(read.code == 2, "\(read.output)")
            #expect(!read.output.contains("nothing of Shadowfax"))
        }
    }
#endif
