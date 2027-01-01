#if os(macOS)
    import Foundation
    import Testing

    // `tools/device.sh`, run with stand-ins for xcodebuild and xcrun: nothing here builds, signs or reaches a phone.
    // The script gets an environment of its own, and its PATH is one folder, made for the run: the two stand-ins and
    // links to the plain tools below. So the real xcodebuild and xcrun are not there to be found, signing file or not.

    private let script = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "tools/device.sh")

    /// Made up. Each line below is built from them, so the file never reads like a signing file, which
    /// `mise run secrets` would rightly stop.
    private let team = "ABCDE12345"
    private let prefix = "org.made.up"

    private let tools = [
        "/bin/bash", "/bin/cat", "/bin/cp", "/bin/mkdir", "/bin/rm",
        "/usr/bin/jq", "/usr/bin/mktemp", "/usr/bin/perl", "/usr/bin/sed",
    ]

    private let xcodebuild = """
    #!/bin/bash
    case "$*" in
    *-showBuildSettings*) [ -f settings ] && cat settings ;;
    *) echo "xcodebuild $*" >>calls
        echo "signing for \(team), \(prefix).traillog, not orgXmadeXup, on UDID-1"
        [ "${FAIL:-}" != build ] || { echo "error: no profile for Ann Example"; exit 65; } ;;
    esac
    """

    private let xcrun = """
    #!/bin/bash
    case "$*" in
    *"list devices"*) for last; do :; done; cp devices.json "$last" ;;
    *) echo "xcrun $*" >>calls
        echo "phone PHONE-1 udid-1 udid1 1234567890123 SERIAL-1"
        [[ -z ${FAIL:-} || " $* " != *" $FAIL "* ]] || exit 1 ;;
    esac
    """

    /// A perl that works on the name asked for and fails on the list, which begins with a brace.
    private let perlFailingOnTheList = """
    #!/bin/bash
    input=$(cat)
    [[ $input != '{'* ]] || exit 2
    printf %s "$input" | /usr/bin/perl "$@"
    """

    private let settings = """
        BUNDLE_ID_PREFIX = \(prefix)
        DEVELOPMENT_TEAM = \(team)
        TARGET_BUILD_DIR = /made up/Products
        WRAPPER_NAME = TrailLog.app
    """

    /// Each made-up device has its own, so that a run shows which one was built for.
    private func udid(of id: String) -> String {
        "UDID-\(id.replacingOccurrences(of: "PHONE-", with: ""))"
    }

    private func device(
        _ id: String, _ name: String?, type: String = "iPhone", reality: String = "physical",
        tunnel: String = "disconnected", pairing: String = "paired",
    ) -> String {
        let named = name.map { "\"name\": \"\($0)\"" } ?? ""
        return """
        {"identifier": "\(id)", "deviceProperties": {\(named)},
         "hardwareProperties": {"deviceType": "\(type)", "reality": "\(reality)", "udid": "\(udid(of: id))",
                                "ecid": 1234567890123, "serialNumber": "SERIAL-1"},
         "connectionProperties": {"pairingState": "\(pairing)", "tunnelState": "\(tunnel)"}}
        """
    }

    private let ann = device("PHONE-1", "Ann’s iPhone")
    private let old = device("PHONE-2", "Bo's \\\"Überphone\\\"")
    private let others = [
        device("SIM", "Sim", reality: "simulated"), device("PAD", "Pad", type: "iPad"),
        device("AWAY", "Away", tunnel: "unavailable"), device("NEW", "New", pairing: "unpaired"),
    ]

    /// How a run ended: its exit, what it showed, the commands it gave, and its log.
    private struct Ran {
        let code: Int32
        let screen, calls, log: String

        init(
            _ phones: [String] = [ann] + others, phone: String = "", settings: String? = settings, fail: String = "",
            perl: String? = nil,
        ) throws {
            let folder = URL.temporaryDirectory.appending(path: "shadowfax-device-\(UUID().uuidString)")
            let bin = folder.appending(path: "bin")
            try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            var standIns = ["xcodebuild": xcodebuild, "xcrun": xcrun]
            standIns["perl"] = perl // in place of the link
            for tool in tools where standIns[URL(filePath: tool).lastPathComponent] == nil {
                let link = bin.appending(path: URL(filePath: tool).lastPathComponent)
                try FileManager.default.createSymbolicLink(at: link, withDestinationURL: URL(filePath: tool))
            }
            for (name, text) in standIns {
                let file = bin.appending(path: name)
                try Data(text.utf8).write(to: file)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
            }
            try settings.map { try Data("\($0)\n".utf8).write(to: folder.appending(path: "settings")) }
            try Data("{\"result\": {\"devices\": [\(phones.joined(separator: ","))]}}".utf8)
                .write(to: folder.appending(path: "devices.json"))

            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(filePath: "/bin/bash")
            process.arguments = [script.path, phone]
            process.currentDirectoryURL = folder
            // Nothing of this process's environment is handed on: no other PATH, no BASH_ENV, no shell functions.
            process.environment = ["PATH": bin.path, "FAIL": fail]
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let output = try pipe.fileHandleForReading.readToEnd() ?? Data()
            process.waitUntilExit()

            func read(_ path: String) -> String {
                (try? String(contentsOf: folder.appending(path: path), encoding: .utf8)) ?? ""
            }
            code = process.terminationStatus
            screen = String(bytes: output, encoding: .utf8) ?? ""
            calls = read("calls")
            log = read(".build/device.log")
            for id in [team, prefix, "PHONE-", "UDID-", "1234567890123", "SERIAL-1"] {
                #expect(!screen.localizedCaseInsensitiveContains(id), "on the screen: \(screen)")
            }
        }
    }

    struct DeviceTaskTests {
        @Test func `it builds, installs and opens, and takes the ids out of the log`() throws {
            let ran = try Ran()

            #expect(ran.code == 0, "\(ran.screen)")
            #expect(ran.screen.contains("Trail Log is open on Ann’s iPhone"))
            #expect(ran.calls.contains("-destination id=UDID-1 "), "\(ran.calls)")
            // Without them an iPhone that is new to the account can't be built for.
            #expect(ran.calls.contains(" -allowProvisioningUpdates"), "\(ran.calls)")
            #expect(ran.calls.contains(" -allowProvisioningDeviceRegistration"), "\(ran.calls)")
            #expect(ran.calls.contains("install app --device PHONE-1 /made up/Products/TrailLog.app"), "\(ran.calls)")
            #expect(ran.calls.contains("process launch --device PHONE-1 \(prefix).traillog"), "\(ran.calls)")
            #expect(ran.log.contains("for <team>, <prefix>.traillog, not orgXmadeXup, on <phone>"), "\(ran.log)")
            #expect(ran.log.contains("phone <phone> <phone> <phone> <phone> <phone>"), "\(ran.log)")
        }

        @Test(arguments: [
            nil,
            "BUNDLE_ID_PREFIX = com.example\nDEVELOPMENT_TEAM = \(team)",
            "BUNDLE_ID_PREFIX = \(prefix)\nDEVELOPMENT_TEAM = ",
        ])
        func `without the signing file, or the settings, it says what to do and builds nothing`(
            settings: String?,
        ) throws {
            let ran = try Ran(settings: settings)

            #expect(ran.code == 1 && ran.calls.isEmpty)
            let says = settings == nil ? "can't read the project's settings" : "copy Config/Local.example.xcconfig"
            #expect(ran.screen.contains(says), "\(ran.screen)")
        }

        @Test(arguments: [
            (others, "", "found no connected iPhone: plug it in"),
            ([], "", "found no connected iPhone: plug it in"),
            (["not json"], "", "found no connected iPhone: plug it in"),
            ([ann], "Nobody", "found no connected iPhone named \"Nobody\""),
            ([ann], "\n", "can't read the name asked for"),
            ([ann, old], "", "say which with --phone: \"Ann’s iPhone\", \"Bo's \"Überphone\"\""),
            ([ann, ann], "Ann's iPhone", "more than one connected iPhone is named"),
        ])
        func `without one iPhone to take it builds nothing`(phones: [String], phone: String, says: String) throws {
            let ran = try Ran(phones, phone: phone)

            #expect(ran.code == 1 && ran.calls.isEmpty)
            #expect(ran.screen.contains(says), "\(ran.screen)")
        }

        @Test func `with no second list no iPhone is taken, asked for as (no name) too`() throws {
            let ran = try Ran([ann], phone: "(no name)", perl: perlFailingOnTheList)

            #expect(ran.code == 1 && ran.calls.isEmpty)
            #expect(ran.screen.contains("found no connected iPhone named \"(no name)\""), "\(ran.screen)")
        }

        @Test func `an iPhone the list gives no UDID for is not built for`() throws {
            let ran = try Ran([ann.replacingOccurrences(of: "\"udid\": \"UDID-1\",", with: "")])

            #expect(ran.code == 1 && ran.calls.isEmpty)
            #expect(ran.screen.contains("gives no UDID for Ann’s iPhone"), "\(ran.screen)")
        }

        @Test(arguments: [
            ([ann, old], "Ann's iPhone", "PHONE-1", "Ann’s iPhone"),
            ([ann, old], "Bo's \"Überphone\"", "PHONE-2", "Bo's \"Überphone\""),
            ([device("PHONE-3", nil)], "", "PHONE-3", "(no name)"),
            // The list's name with its dots apart, which Process does to the one asked for.
            ([ann, device("PHONE-4", "Zoe\u{308}")], "Zoë", "PHONE-4", "Zoë"),
        ])
        func `the iPhone taken is the one said`(phones: [String], phone: String, id: String, name: String) throws {
            let ran = try Ran(phones, phone: phone)

            #expect(ran.code == 0, "\(ran.screen)")
            #expect(ran.calls.contains("-destination id=\(udid(of: id)) "), "\(ran.calls)")
            #expect(ran.calls.contains("--device \(id) "), "\(ran.calls)")
            #expect(ran.screen.contains("is open on \(name)"), "\(ran.screen)")
        }

        @Test(arguments: [
            ("build", "the build failed, see .build/device.log"),
            ("install", "it couldn't be installed"),
            ("launch", "it is installed but didn't open"),
        ])
        func `a step that fails is the last one, and no line of the log is shown`(step: String, says: String) throws {
            let ran = try Ran(fail: step)

            #expect(ran.code == 1)
            #expect(ran.screen.contains(says), "\(ran.screen)")
            #expect(ran.screen.contains(".build/device.log, which isn't for sharing"), "\(ran.screen)")
            #expect(!ran.screen.contains("Ann Example") && !ran.screen.contains("signing for"), "\(ran.screen)")
            #expect(ran.calls.contains("process launch") == (step == "launch"), "\(ran.calls)")
        }
    }
#endif
