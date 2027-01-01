#if os(macOS)
    import Testing

    // The cases. The stand-ins they run `tools/taps.sh` with are in TapsStandIns.swift.

    struct TapsTests {
        @Test func `a green run says that nothing was tried again`() throws {
            let taps = try Taps([.passed])

            #expect(taps.code == 0, "\(taps.output)")
            #expect(taps.runs == 1)
            for line in ["taps: ran 2 tests", "second tries: 0", "runner restarts: 0"] {
                #expect(taps.output.contains(line), "\(taps.output)")
            }
            #expect(!taps.output.contains("::"))
            // Well past the 23 s after which macOS wrote the one report seen.
            #expect(taps.calls.components(separatedBy: "sleep 60\n").count == 2, "\(taps.calls)")
        }

        @Test func `a test that fails once and then passes leaves a green run that says so`() throws {
            let first = Run.failedOnce.changed { $0.failures = [(twoTest, "no row\nat 50% of it")] }

            let taps = try Taps([first, .passedThen])

            #expect(taps.code == 0, "\(taps.output)")
            #expect(taps.output.contains("\nSECOND TRY: \(twoTest): no row at 50% of it\n"), "\(taps.output)")
            let warning = "::warning::SECOND TRY: \(twoTest): no row at 50%25 of it\n"
            #expect(taps.output.contains(warning), "\(taps.output)")
            // Tests are counted, not tries.
            #expect(taps.output.contains("taps: ran 2 tests"), "\(taps.output)")
            #expect(taps.output.contains("second tries: 1"), "\(taps.output)")
            // That one alone, with Trail Log taken off the simulator before each run.
            #expect(taps.calls.contains("xcodebuild test-without-building"))
            #expect(taps.calls.contains("-only-testing:TrailLogTaps/ParityTaps/testTwo "), "\(taps.calls)")
            #expect(!taps.calls.contains("-only-testing:TrailLogTaps/TrailLogTaps/testOne"), "\(taps.calls)")
            #expect(taps.calls.components(separatedBy: "simctl uninstall").count == 3, "\(taps.calls)")
            // One wait for the part, before it says green, and not one a try.
            #expect(taps.calls.components(separatedBy: "sleep 60\n").count == 2, "\(taps.calls)")
            #expect(taps.folders.contains("pictures") && taps.folders.contains("pictures-second"), "\(taps.folders)")
        }

        @Test func `a test that fails twice fails the run`() throws {
            let taps = try Taps([.failedOnce, .failedThen])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains("failed twice: \(twoTest)"), "\(taps.output)")
            #expect(taps.runs == 2)
            #expect(!taps.calls.contains("sleep"), "a red run waits for nothing: \(taps.calls)")
        }

        @Test(arguments: [
            ("left no result, second.xcresult", Run.passedThen.changed { $0.hasResult = false }),
            ("the second try's result can't be read", Run.passedThen.changed { $0.hasSummary = false }),
            ("did not pass every test", Run.passedThen.changed { $0.status = 65 }),
            ("did not pass every test", Run(status: 0, tests: [(twoTest, "Skipped")])),
            ("did not pass every test", Run(status: 0, tests: [])),
            ("did not pass every test", Run(status: 0, tests: [(oneTest, "Passed")])),
            ("Trail Log crashed", Run.passedThen.changed { $0.files = ["diagnostics/TrailLog-made-up.ips": "{}"] }),
            ("attachments of second.xcresult can't be read", Run.passedThen.changed { $0.files = ["nopictures": ""] }),
        ]) private func `a second try that isn't a plain yes fails the run`(_ words: String, second: Run) throws {
            let taps = try Taps([.failedOnce, second])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains(words), "\(taps.output)")
        }

        @Test(arguments: [
            ("ended with 70", Run.failedOnce.changed { $0.status = 70 }),
            ("a failure is not a test's", Run.failedOnce.changed {
                $0.failures.append(("TrailLogTaps-Runner (1) encountered an error", "it stopped"))
            }),
            ("the counts don't add up", Run.failedOnce.changed { $0.failed = 2 }),
            ("the counts don't add up", Run(status: 65, tests: [(oneTest, "Passed"), (twoTest, "Passed")])),
            ("the counts don't add up", Run.failedOnce.changed { $0.failures = [] }),
            ("left no result", Run.failedOnce.changed { $0.hasResult = false }),
            ("the result can't be read", Run.failedOnce.changed { $0.hasSummary = false }),
            ("diagnostics of result.xcresult can't be read", Run.failedOnce.changed { $0.files = ["broken": ""] }),
            ("attachments of result.xcresult can't be read", Run.failedOnce.changed { $0.files = ["nopictures": ""] }),
            ("speak of a crash, or of an app that is gone", Run.failedOnce.changed {
                $0.failures = [(twoTest, "Crash: TrailLog at main")]
            }),
            ("speak of a crash, or of an app that is gone", Run.failedOnce.changed {
                $0.failures = [(twoTest, "Application com.example.traillog is not running")]
            }),
            ("Trail Log crashed: TrailLog-2027-01-01.ips", Run.failedOnce.changed {
                $0.files = ["diagnostics/reports/TrailLog-2027-01-01.ips": "{}"]
            }),
            ("Trail Log crashed: 0A1B.ips", Run.failedOnce.changed {
                $0.files = ["attachments/0A1B.ips": crashReport(of: "com.example.traillog")]
            }),
            ("Trail Log crashed: TrailLog-made-up.ips", Run.failedOnce.changed {
                $0.crashed = crashReport(of: "com.example.traillog")
            }),
        ]) private func `no second try, and a red run`(_ words: String, first: Run) throws {
            let taps = try Taps([first, .passedThen])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains(words), "\(taps.output)")
            #expect(taps.runs == 1, "\(taps.output)")
        }

        @Test(arguments: [nil, 3])
        func `no second try when it can't be told that every test ran`(listed: Int?) throws {
            let taps = try Taps([.failedOnce, .passedThen], listed: listed)

            #expect(taps.code != 0, "\(taps.output)")
            let words = listed == nil ? "the tests can't be listed" : "3 tests are listed"
            #expect(taps.output.contains(words), "\(taps.output)")
            #expect(taps.runs == 1, "\(taps.output)")
        }

        @Test func `the crash reports of other programs change nothing`() throws {
            let first = Run.failedOnce.changed {
                $0.files = [
                    "diagnostics/intelligencetasksd-1.ips": crashReport(of: "com.apple.intelligencetasksd"),
                    "diagnostics/TrailLogTaps-Runner-1.ips":
                        crashReport(of: "com.example.traillog.TrailLogTaps.xctrunner"),
                ]
            }

            let taps = try Taps([first, .passedThen])

            #expect(taps.code == 0, "\(taps.output)")
        }

        @Test func `a crash of Trail Log fails a run whose tests passed`() throws {
            let taps = try Taps([Run.passed.changed { $0.crashed = crashReport(of: "com.example.traillog") }])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains("Trail Log crashed"), "\(taps.output)")
        }

        /// The report of a crash near the end is not there yet when xcodebuild ends.
        @Test(arguments: [[Run.passed], [.failedOnce, .passedThen]])
        func `a crash report that comes late still fails the run`(runs: [Run]) throws {
            let taps = try Taps(runs, late: crashReport(of: "com.example.traillog"))

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains("Trail Log crashed: TrailLog-late.ips"), "\(taps.output)")
            // A report found only in macOS's folder is kept, or nobody could read it off a runner.
            #expect(taps.folders.contains("crash-reports"), "\(taps.folders)")
        }

        @Test func `attachments that can't be read fail a run whose tests passed`() throws {
            let taps = try Taps([Run.passed.changed { $0.files = ["nopictures": ""] }])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains("the attachments of result.xcresult can't be read"), "\(taps.output)")
        }

        @Test func `a crash on another simulator is not this run's`() throws {
            let elsewhere = crashReport(of: "com.example.traillog").replacing("UDID-SIM", with: "UDID-OTHER")

            let taps = try Taps([Run.passed.changed { $0.crashed = elsewhere }])

            #expect(taps.code == 0, "\(taps.output)")
        }

        @Test func `a runner that never began is started once more`() throws {
            let taps = try Taps([.neverBegan, .passed])

            #expect(taps.code == 0, "\(taps.output)")
            #expect(taps.runs == 2)
            #expect(taps.output.contains("::warning::SECOND START: the test runner never began"), "\(taps.output)")
            #expect(taps.output.contains("runner restarts: 1"), "\(taps.output)")
            #expect(taps.output.contains("taps: ran 2 tests"), "\(taps.output)")
        }

        @Test func `a runner that never begins twice fails the run`() throws {
            let taps = try Taps([.neverBegan, .neverBegan, .passed])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.runs == 2)
        }

        @Test func `a runner that broke off after a test began is not started again`() throws {
            let broken = Run.neverBegan.changed { $0.log = Run.passed.log }

            let taps = try Taps([broken, .passed])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.runs == 1)
        }

        @Test func `a log that says nothing does not show that no test began`() throws {
            let taps = try Taps([Run.neverBegan.changed { $0.log = "" }, .passed])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.runs == 1)
        }

        @Test func `lost taps and late readings are counted over both tries`() throws {
            func manifest(_ name: String) -> [String: String] {
                ["attachments/manifest.json": "[{\"suggestedHumanReadableName\" : \"\(name)_0_A.txt\"}]"]
            }

            let taps = try Taps([
                Run.failedOnce.changed { $0.files = manifest("lost-tap-menu.flag") },
                Run.passedThen.changed { $0.files = manifest("late-sheet-short-3") },
            ])

            #expect(taps.code == 0, "\(taps.output)")
            for line in ["LOST TAP: menu.flag", "lost taps: 1", "LATE: sheet-short-3", "late readings: 1"] {
                #expect(taps.output.contains("\(line)\n"), "\(taps.output)")
            }
        }

        @Test(arguments: [
            ("a test failed and xcodebuild passed", Run.failedOnce.changed { $0.status = 0 }),
            ("no test ran", Run(status: 0, tests: [])),
        ]) private func `an exit of zero is not enough`(_ what: String, first: Run) throws {
            #expect(try Taps([first]).code != 0, "\(what)")
        }

        /// macOS's bash ends with 0 where `set -u` stops a script that has an EXIT trap.
        @Test func `a script that stops half way is a red run`() throws {
            #expect(try Taps([.passed], environment: [:]).code != 0)
        }
    }
#endif
