#if os(macOS)
    import Foundation
    import Testing

    // `tools/taps.sh`, run with stand-ins for xcodebuild, xcrun and xcbeautify: no simulator, nothing built or pressed.
    // Each run of xcodebuild answers with the next made-up `Run`. The script gets a folder and an environment of its
    // own, and its PATH is one folder: the stand-ins and links to the plain tools below.

    private let tools = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "tools")

    private let plain = [
        "/bin/bash", "/bin/cat", "/bin/cp", "/bin/mkdir", "/bin/mv", "/bin/rm", "/bin/sh", "/usr/bin/basename",
        "/usr/bin/find", "/usr/bin/grep", "/usr/bin/jq", "/usr/bin/sed", "/usr/bin/sort", "/usr/bin/tee",
    ]

    private let xcodebuild = """
    #!/bin/bash
    echo "xcodebuild $*" >>calls
    result= listed= previous=
    for argument; do
        case $previous in
        -resultBundlePath) result=$argument ;;
        -test-enumeration-output-path) listed=$argument ;;
        esac
        previous=$argument
    done
    if [ -n "$listed" ]; then
        [ -f listed.json ] || exit 70
        exec cp listed.json "$listed"
    fi
    echo x >>count
    run=runs/$(grep -c x count)
    [ -d "$run" ] || exit 99
    [ ! -f "$run/log" ] || cat "$run/log"
    [ ! -d "$run/result" ] || cp -R "$run/result" "$result"
    [ ! -f "$run/crashed" ] || cp "$run/crashed" "$HOME/Library/Logs/DiagnosticReports/TrailLog-made-up.ips"
    exit "$(cat "$run/status")"
    """

    private let xcrun = """
    #!/bin/bash
    echo "xcrun $*" >>calls
    path= out= previous=
    for argument; do
        case $previous in
        --path) path=$argument ;;
        --output-path) out=$argument ;;
        esac
        previous=$argument
    done
    case "$*" in
    *"test-results summary"*) cat "$path/summary.json" ;;
    *"test-results tests"*) cat "$path/tests.json" ;;
    *"export attachments"*)
        mkdir -p "$out"
        [ ! -d "$path/attachments" ] || cp -R "$path/attachments/." "$out"
        ;;
    *"export diagnostics"*)
        [ ! -f "$path/broken" ] || exit 1
        mkdir -p "$out"
        [ ! -d "$path/diagnostics" ] || cp -R "$path/diagnostics/." "$out"
        ;;
    esac
    """

    private let standIns = [
        "bin/xcodebuild": xcodebuild,
        "bin/xcrun": xcrun,
        "bin/xcbeautify": "#!/bin/bash\ncat\n",
        "tools/simulator.sh": "echo UDID-SIM\n",
        "tools/taps-record.sh": "exit 0\n",
    ]

    private let (one, two) = ("TrailLogTaps/testOne()", "ParityTaps/testTwo()")

    /// What one run of xcodebuild leaves: its exit, what it printed, and its result.
    private struct Run {
        var status: Int
        /// Each test case of the result, and how it ended.
        var tests: [(String, String)]
        /// The failures the summary names: whose each is, and its words.
        var failures: [(String, String)] = []
        var log = "Test Case '-[TrailLogTaps.TrailLogTaps testOne]' started.\n"
        /// Files of the result, by their path in it.
        var files: [String: String] = [:]
        /// `failedTests` as the summary has it, if not the count of the failed cases.
        var failed: Int?
        /// A report macOS wrote while it ran.
        var crashed: String?
        var hasResult = true
        var hasSummary = true

        static let passed = Run(status: 0, tests: [(one, "Passed"), (two, "Passed")])
        /// The first run, with the second test failed.
        static let failedOnce = Run(status: 65, tests: [(one, "Passed"), (two, "Failed")], failures: [(two, "no row")])
        static let passedThen = Run(status: 0, tests: [(two, "Passed")])
        static let failedThen = Run(status: 65, tests: [(two, "Failed")], failures: [(two, "no row again")])
        static let neverBegan: Run = {
            let runner = "TrailLogTaps-Runner (7544) encountered an error"
            return Run(
                status: 65, tests: [(runner, "Failed")],
                failures: [(runner, "The test runner crashed while preparing to run tests: TrailLogTaps-Runner")],
                log: "Testing failed:\n",
            )
        }()

        func changed(_ change: (inout Run) -> Void) -> Run {
            var run = self
            change(&run)
            return run
        }

        func write(to folder: URL) throws {
            func json(_ value: Any) throws -> Data {
                try JSONSerialization.data(withJSONObject: value)
            }
            func file(_ path: String, _ data: Data) throws {
                let url = folder.appending(path: path)
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                )
                try data.write(to: url)
            }
            try file("status", Data("\(status)".utf8))
            try file("log", Data(log.utf8))
            try crashed.map { try file("crashed", Data($0.utf8)) }
            guard hasResult else { return }
            let count = { (result: String) in tests.count { $0.1 == result } }
            if hasSummary {
                try file("result/summary.json", json([
                    "totalTestCount": tests.count, "passedTests": count("Passed"), "expectedFailures": 0,
                    "failedTests": failed ?? count("Failed"),
                    "testFailures": failures.map { ["testIdentifierString": $0.0, "failureText": $0.1] },
                ] as [String: Any]))
            }
            let cases = tests.map { ["nodeType": "Test Case", "nodeIdentifier": $0.0, "result": $0.1] }
            try file("result/tests.json", json(["testNodes": [["nodeType": "Test Suite", "children": cases]]]))
            for (path, text) in files {
                try file("result/\(path)", Data(text.utf8))
            }
        }
    }

    /// A run of the script: its exit, what it showed, the commands it gave and the folders of pictures it left.
    private struct Taps {
        let code: Int32
        let output, calls: String
        let folders: [String]

        var runs: Int {
            calls.split(separator: "\n").count { $0.hasPrefix("xcodebuild test") && !$0.contains("-enumerate-tests") }
        }

        /// `listed` is how many tests xcodebuild lists, or none for a list it can't give.
        init(_ runs: [Run], listed: Int? = 2, environment: [String: String] = ["SIM_BUILD": "X=1"]) throws {
            let folder = URL.temporaryDirectory.appending(path: "shadowfax-taps-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: folder) }
            let bin = folder.appending(path: "bin")
            let reports = folder.appending(path: "home/Library/Logs/DiagnosticReports")
            for made in [bin, reports, folder.appending(path: "tools"), folder.appending(path: ".build")] {
                try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
            }
            for tool in plain {
                try FileManager.default.createSymbolicLink(
                    at: bin.appending(path: URL(filePath: tool).lastPathComponent),
                    withDestinationURL: URL(filePath: tool),
                )
            }
            for (path, text) in standIns {
                let file = folder.appending(path: path)
                try Data(text.utf8).write(to: file)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
            }
            for script in ["taps.sh", "taps-part.sh"] {
                try FileManager.default.copyItem(
                    at: tools.appending(path: script), to: folder.appending(path: "tools/\(script)"),
                )
            }
            for (number, run) in runs.enumerated() {
                try run.write(to: folder.appending(path: "runs/\(number + 1)"))
            }
            if let listed {
                let tests = Array(repeating: ["identifier": "made up"], count: listed)
                try JSONSerialization.data(withJSONObject: ["values": [["enabledTests": tests]]])
                    .write(to: folder.appending(path: "listed.json"))
            }

            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(filePath: "/bin/bash")
            process.arguments = ["tools/taps.sh", "Shadowfax"]
            process.currentDirectoryURL = folder
            process.environment = environment.merging(
                ["PATH": bin.path, "HOME": folder.appending(path: "home").path],
            ) { $1 }
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let said = try pipe.fileHandleForReading.readToEnd() ?? Data()
            process.waitUntilExit()

            code = process.terminationStatus
            output = String(bytes: said, encoding: .utf8) ?? ""
            calls = (try? String(contentsOf: folder.appending(path: "calls"), encoding: .utf8)) ?? ""
            folders = (try? FileManager.default.contentsOfDirectory(
                atPath: folder.appending(path: ".build/taps").path,
            )) ?? []
        }
    }

    private func report(of bundle: String) -> String {
        """
        {"app_name":"made up","bundleID":"\(bundle)"}
        "procPath" : "CoreSimulator/Devices/UDID-SIM/data/made-up"
        """
    }

    struct TapsTests {
        @Test func `a green run says that nothing was tried again`() throws {
            let taps = try Taps([.passed])

            #expect(taps.code == 0, "\(taps.output)")
            #expect(taps.runs == 1)
            for line in ["taps: ran 2 tests", "second tries: 0", "runner restarts: 0"] {
                #expect(taps.output.contains(line), "\(taps.output)")
            }
            #expect(!taps.output.contains("::"))
        }

        @Test func `a test that fails once and then passes leaves a green run that says so`() throws {
            let first = Run.failedOnce.changed { $0.failures = [(two, "no row\nat 50% of it")] }

            let taps = try Taps([first, .passedThen])

            #expect(taps.code == 0, "\(taps.output)")
            #expect(taps.output.contains("\nSECOND TRY: \(two): no row at 50% of it\n"), "\(taps.output)")
            #expect(taps.output.contains("::warning::SECOND TRY: \(two): no row at 50%25 of it\n"), "\(taps.output)")
            // Tests are counted, not tries.
            #expect(taps.output.contains("taps: ran 2 tests"), "\(taps.output)")
            #expect(taps.output.contains("second tries: 1"), "\(taps.output)")
            // That one alone, with Trail Log taken off the simulator before each run.
            #expect(taps.calls.contains("xcodebuild test-without-building"))
            #expect(taps.calls.contains("-only-testing:TrailLogTaps/ParityTaps/testTwo "), "\(taps.calls)")
            #expect(!taps.calls.contains("-only-testing:TrailLogTaps/TrailLogTaps/testOne"), "\(taps.calls)")
            #expect(taps.calls.components(separatedBy: "simctl uninstall").count == 3, "\(taps.calls)")
            #expect(taps.folders.contains("pictures") && taps.folders.contains("pictures-second"), "\(taps.folders)")
        }

        @Test func `a test that fails twice fails the run`() throws {
            let taps = try Taps([.failedOnce, .failedThen])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains("failed twice: \(two)"), "\(taps.output)")
            #expect(taps.runs == 2)
        }

        @Test(arguments: [
            ("left no result, second.xcresult", Run.passedThen.changed { $0.hasResult = false }),
            ("the second try's result can't be read", Run.passedThen.changed { $0.hasSummary = false }),
            ("did not pass every test", Run.passedThen.changed { $0.status = 65 }),
            ("did not pass every test", Run(status: 0, tests: [(two, "Skipped")])),
            ("did not pass every test", Run(status: 0, tests: [])),
            ("did not pass every test", Run(status: 0, tests: [(one, "Passed")])),
            ("Trail Log crashed", Run.passedThen.changed { $0.files = ["diagnostics/TrailLog-made-up.ips": "{}"] }),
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
            ("the counts don't add up", Run(status: 65, tests: [(one, "Passed"), (two, "Passed")])),
            ("the counts don't add up", Run.failedOnce.changed { $0.failures = [] }),
            ("left no result", Run.failedOnce.changed { $0.hasResult = false }),
            ("the result can't be read", Run.failedOnce.changed { $0.hasSummary = false }),
            ("a crash of Trail Log can't be ruled out", Run.failedOnce.changed { $0.files = ["broken": ""] }),
            ("going by what the failure says", Run.failedOnce.changed {
                $0.failures = [(two, "Crash: TrailLog at main")]
            }),
            ("going by what the failure says", Run.failedOnce.changed {
                $0.failures = [(two, "Application com.example.traillog is not running")]
            }),
            ("Trail Log crashed: TrailLog-2027-01-01.ips", Run.failedOnce.changed {
                $0.files = ["diagnostics/reports/TrailLog-2027-01-01.ips": "{}"]
            }),
            ("Trail Log crashed: 0A1B.ips", Run.failedOnce.changed {
                $0.files = ["attachments/0A1B.ips": report(of: "com.example.traillog")]
            }),
            ("Trail Log crashed: TrailLog-made-up.ips", Run.failedOnce.changed {
                $0.crashed = report(of: "com.example.traillog")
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
                    "diagnostics/intelligencetasksd-1.ips": report(of: "com.apple.intelligencetasksd"),
                    "diagnostics/TrailLogTaps-Runner-1.ips": report(of: "com.example.traillog.TrailLogTaps.xctrunner"),
                ]
            }

            let taps = try Taps([first, .passedThen])

            #expect(taps.code == 0, "\(taps.output)")
        }

        @Test func `a crash of Trail Log fails a run whose tests passed`() throws {
            let taps = try Taps([Run.passed.changed { $0.crashed = report(of: "com.example.traillog") }])

            #expect(taps.code != 0, "\(taps.output)")
            #expect(taps.output.contains("Trail Log crashed"), "\(taps.output)")
        }

        @Test func `a crash on another simulator is not this run's`() throws {
            let elsewhere = report(of: "com.example.traillog").replacing("UDID-SIM", with: "UDID-OTHER")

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
