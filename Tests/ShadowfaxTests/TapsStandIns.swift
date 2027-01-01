#if os(macOS)
    import Foundation
    import Testing

    // `tools/taps.sh`, run with stand-ins for xcodebuild, xcrun, xcbeautify and sleep: no simulator, nothing pressed.
    // Each run of xcodebuild answers with the next made-up `Run`. The script gets a folder and an environment of its
    // own, and its PATH is one folder: the stand-ins and links to the plain tools below.

    private let scripts = URL(filePath: #filePath)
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
        [ ! -f "$path/nopictures" ] || exit 1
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

    /// The wait for a late crash report, which comes while the script waits.
    private let sleepStandIn = """
    #!/bin/bash
    echo "sleep $*" >>calls
    [ ! -f late ] || cp late "$HOME/Library/Logs/DiagnosticReports/TrailLog-late.ips"
    """

    private let standIns = [
        "bin/xcodebuild": xcodebuild,
        "bin/xcrun": xcrun,
        "bin/xcbeautify": "#!/bin/bash\ncat\n",
        "bin/sleep": sleepStandIn,
        "tools/simulator.sh": "echo UDID-SIM\n",
        "tools/taps-record.sh": "exit 0\n",
    ]

    let (oneTest, twoTest) = ("TrailLogTaps/testOne()", "ParityTaps/testTwo()")

    /// What one run of xcodebuild leaves: its exit, what it printed, and its result.
    struct Run {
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

        static let passed = Run(status: 0, tests: [(oneTest, "Passed"), (twoTest, "Passed")])
        /// The first run, with the second test failed.
        static let failedOnce = Run(
            status: 65, tests: [(oneTest, "Passed"), (twoTest, "Failed")], failures: [(twoTest, "no row")],
        )
        static let passedThen = Run(status: 0, tests: [(twoTest, "Passed")])
        static let failedThen = Run(status: 65, tests: [(twoTest, "Failed")], failures: [(twoTest, "no row again")])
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

    /// The folder a run gets: the plain tools, the stand-ins and the two real scripts.
    private func lay(_ folder: URL) throws {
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
                at: scripts.appending(path: script), to: folder.appending(path: "tools/\(script)"),
            )
        }
    }

    /// A run of the script: its exit, what it showed, the commands it gave and the folders of pictures it left.
    struct Taps {
        let code: Int32
        let output, calls: String
        let folders: [String]

        var runs: Int {
            calls.split(separator: "\n").count { $0.hasPrefix("xcodebuild test") && !$0.contains("-enumerate-tests") }
        }

        /// `listed` is how many tests xcodebuild lists, or none for a list it can't give. `late` is a crash report
        /// that macOS writes only while the script waits for one.
        init(
            _ runs: [Run], listed: Int? = 2, late: String? = nil, environment: [String: String] = ["SIM_BUILD": "X=1"],
        ) throws {
            let folder = URL.temporaryDirectory.appending(path: "shadowfax-taps-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: folder) }
            try lay(folder)
            for (number, run) in runs.enumerated() {
                try run.write(to: folder.appending(path: "runs/\(number + 1)"))
            }
            try late.map { try Data($0.utf8).write(to: folder.appending(path: "late")) }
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
                ["PATH": folder.appending(path: "bin").path, "HOME": folder.appending(path: "home").path],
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

    func crashReport(of bundle: String) -> String {
        """
        {"app_name":"made up","bundleID":"\(bundle)"}
        "procPath" : "CoreSimulator/Devices/UDID-SIM/data/made-up"
        """
    }
#endif
