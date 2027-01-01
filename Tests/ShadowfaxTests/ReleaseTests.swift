#if os(macOS)
    import Foundation
    import Testing

    // `tools/release.sh`, run on a made-up git repository with a stand-in for `gh`: nothing is asked of GitHub. The
    // script gets a folder and an environment of its own, and its PATH is one folder: the stand-in and links to the
    // plain tools below.

    private let script = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "tools/release.sh")

    private let plain = ["/bin/bash", "/bin/cat", "/usr/bin/git", "/usr/bin/grep", "/usr/bin/jq"]

    /// Answers from files in `github/`, with the script's own `--jq`, and lists the runs of ci.yml by what the query
    /// asks for, as GitHub does. A `null` is an empty line, as `gh` prints it. A file that isn't there is an answer
    /// that can't be had.
    private let standIn = #"""
    #!/bin/bash
    set -o pipefail
    echo "gh $*" >>calls
    filter= previous=
    for argument; do
        [ "$previous" != --jq ] || filter=$argument
        previous=$argument
    done
    shown() { jq -r "$filter | if . == null then \"\" else . end" "$@"; }
    case "$*" in
    "release create "*)
        cat >page
        [ ! -f github/refuses ]
        ;;
    *"/actions/workflows/ci.yml/runs?"*)
        query=${2#*\?}
        jq --arg query "$query" '($query | split("&") | map(split("=") | {(.[0]): .[1]}) | add) as $q
            | {workflow_runs: map(select(.head_sha == ($q.head_sha // .head_sha)
                and .head_branch == ($q.branch // .head_branch) and .event == ($q.event // .event)))}' \
            github/runs.json | shown
        ;;
    *"/actions/runs/"*"/jobs?"*)
        run=${2#*/actions/runs/}
        shown "github/jobs-${run%%/*}.json"
        ;;
    *"/releases?"*) shown github/releases.json ;;
    *) exit 9 ;;
    esac
    """#

    private let writtenNotes = "What is new.\n\n- A thing, with `code`, $HOME and a 100% <mark>.\n"

    /// As master's own run of the tag's commit is. Without a `sha` it is of that commit.
    private struct CIRun {
        var event = "push"
        var branch = "master"
        var sha: String?
    }

    /// The repository and GitHub's answers, as they are when all is well. A case changes what it needs.
    private struct World {
        var tag = "1.2.3"
        var notes: String? = writtenNotes
        /// Whether the tag's commit is on master, and whether there is a master at all.
        var merged = true
        var trunk = true
        var annotated = false
        /// The one run of ci.yml that GitHub knows, if any.
        var run: CIRun? = CIRun()
        /// The jobs of that run: `nil` for the conclusion of one that hasn't ended.
        var jobs: [(String, String?)]? = [("checks", "success"), ("ci-gate", "success")]
        /// The jobs of a second, newer run of that commit, which GitHub lists first.
        var newer: [(String, String?)]?
        var pages: [String]? = ["1.2.2", "1.2.30"]
        var refuses = false
        var runsRead = true
    }

    /// The folder a run gets, and the environment: nothing of this Mac's git configuration is read.
    private struct Folder {
        let url = URL.temporaryDirectory.appending(path: "shadowfax-release-\(UUID().uuidString)")
        var environment: [String: String] {
            [
                "PATH": url.appending(path: "bin").path, "HOME": url.path, "GIT_CONFIG_NOSYSTEM": "1",
                "GIT_AUTHOR_NAME": "made up", "GIT_AUTHOR_EMAIL": "made-up@example.com",
                "GIT_COMMITTER_NAME": "made up", "GIT_COMMITTER_EMAIL": "made-up@example.com",
                "GITHUB_REPOSITORY": "made/up",
            ]
        }

        /// The plain tools and the stand-in.
        func lay() throws {
            for made in ["bin", "github", "docs/releases"] {
                try FileManager.default.createDirectory(
                    at: url.appending(path: made), withIntermediateDirectories: true,
                )
            }
            for tool in plain {
                try FileManager.default.createSymbolicLink(
                    at: url.appending(path: "bin/\(URL(filePath: tool).lastPathComponent)"),
                    withDestinationURL: URL(filePath: tool),
                )
            }
            try write("bin/gh", standIn)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: url.appending(path: "bin/gh").path,
            )
        }

        func write(_ path: String, _ text: String) throws {
            try Data(text.utf8).write(to: url.appending(path: path))
        }

        func read(_ path: String) -> String? {
            try? String(contentsOf: url.appending(path: path), encoding: .utf8)
        }

        func run(_ arguments: [String], tag: String = "") throws -> (Int32, String) {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = url.appending(path: "bin/\(arguments[0])")
            process.arguments = Array(arguments.dropFirst())
            process.currentDirectoryURL = url
            process.environment = environment.merging(["GITHUB_REF_NAME": tag]) { $1 }
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let said = try pipe.fileHandleForReading.readToEnd() ?? Data()
            process.waitUntilExit()
            return (process.terminationStatus, String(bytes: said, encoding: .utf8) ?? "")
        }

        @discardableResult func git(_ arguments: String...) throws -> String {
            let (status, said) = try run(["git"] + arguments)
            try #require(status == 0, "git \(arguments): \(said)")
            return said.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        /// A first commit and the tagged one, which has the notes. Answers the tagged commit.
        func commit(_ world: World) throws -> String {
            try git("init", "--quiet", "--initial-branch=master")
            try git("commit", "--quiet", "--allow-empty", "-m", "first")
            let first = try git("rev-parse", "HEAD")
            try world.notes.map { try write("docs/releases/\(world.tag).md", $0) }
            try git("add", "docs")
            try git("commit", "--quiet", "--allow-empty", "-m", "the tagged one")
            let sha = try git("rev-parse", "HEAD")
            // git refuses some of the names, which the script must refuse by itself.
            let flags = world.annotated ? ["-a", "-m", "annotated"] : []
            _ = try run(["git", "tag"] + flags + [world.tag])
            if world.trunk {
                try git("update-ref", "refs/remotes/origin/master", world.merged ? sha : first)
            }
            // The notes come from the tag's commit, not from what is lying about.
            try write("docs/releases/\(world.tag).md", "not the tag's")
            return sha
        }

        /// GitHub's answers about that commit.
        func answers(_ world: World, sha: String) throws {
            func answer(_ name: String, _ value: Any) throws {
                try JSONSerialization.data(withJSONObject: value).write(to: url.appending(path: "github/\(name)"))
            }
            if world.runsRead {
                let older = world.run.map { (7, $0) }
                let newer = world.newer.map { _ in (8, CIRun()) }
                try answer("runs.json", [newer, older].compactMap(\.self).map { id, run in
                    ["id": id, "event": run.event, "head_branch": run.branch, "head_sha": run.sha ?? sha]
                        as [String: Any]
                })
            }
            for (id, jobs) in [(7, world.jobs), (8, world.newer)] {
                try jobs.map { jobs in
                    try answer("jobs-\(id).json", ["jobs": jobs.map { name, conclusion in
                        ["name": name, "conclusion": conclusion.map { $0 as Any } ?? NSNull()]
                    }])
                }
            }
            try world.pages.map { try answer("releases.json", $0.map { ["tag_name": $0] }) }
            if world.refuses {
                try write("github/refuses", "")
            }
        }
    }

    /// A run of the script: its exit, what it showed, the commands it gave `gh` and the page it made.
    private struct Release {
        let code: Int32
        let output, calls, sha: String
        let page: String?

        var made: Bool {
            calls.contains("gh release create")
        }

        init(_ world: World) throws {
            let folder = Folder()
            defer { try? FileManager.default.removeItem(at: folder.url) }
            try folder.lay()
            sha = try folder.commit(world)
            try folder.answers(world, sha: sha)
            (code, output) = try folder.run(["bash", script.path], tag: world.tag)
            calls = folder.read("calls") ?? ""
            page = folder.read("page")
        }
    }

    private func changed(_ change: (inout World) -> Void) -> World {
        var world = World()
        change(&world)
        return world
    }

    struct ReleaseTests {
        @Test(arguments: [false, true])
        func `a green tag gets its page`(annotated: Bool) throws {
            let release = try Release(changed { $0.annotated = annotated })

            #expect(release.code == 0, "\(release.output)")
            let create = "gh release create 1.2.3 --repo made/up --verify-tag --title 1.2.3 --notes-file -\n"
            #expect(release.calls.contains(create), "\(release.calls)")
            #expect(release.page == writtenNotes)
            // Master's own run of this very commit is what is asked for.
            let runs = "repos/made/up/actions/workflows/ci.yml/runs?branch=master&event=push&head_sha=\(release.sha) "
            #expect(release.calls.contains(runs), "\(release.calls)")
        }

        @Test(arguments: ["v1.2.3", "1.2", "1.2.3-beta", "1.2.3.4", "latest", "", "1.2.3;id", "$(id).2.3"])
        func `a tag that is not X.Y.Z asks GitHub nothing`(tag: String) throws {
            let release = try Release(changed {
                $0.tag = tag
                $0.notes = nil
            })

            #expect(release.code != 0, "\(release.output)")
            #expect(release.output.contains("is not X.Y.Z"), "\(release.output)")
            #expect(release.calls.isEmpty, "\(release.calls)")
        }

        @Test(arguments: [
            ("is not on master", changed { $0.merged = false }),
            ("master can't be read", changed { $0.trunk = false }),
            ("has no run on master", changed { $0.run = nil }),
            ("has no run on master", changed { $0.run?.event = "pull_request" }),
            ("has no run on master", changed { $0.run?.branch = "a-branch" }),
            ("has no run on master", changed { $0.run?.sha = "0123abc" }),
            ("ci-gate is not green", changed { $0.jobs = [("checks", "failure"), ("ci-gate", "failure")] }),
            ("ci-gate is not green", changed { $0.jobs = [("ci-gate", "cancelled")] }),
            ("ci-gate is not green", changed { $0.jobs = [("ci-gate", "skipped")] }),
            ("ci-gate is not green", changed { $0.jobs = [("ci-gate", nil)] }),
            ("ci-gate is not green", changed { $0.jobs = [("checks", "success")] }),
            ("ci-gate is not green", changed { $0.jobs = [("ci-gate", "success"), ("ci-gate", nil)] }),
            ("ci-gate is not green", changed { $0.jobs = [("ci-gate", "success"), ("ci-gate", "failure")] }),
            ("ci-gate is not green", changed { $0.newer = [("ci-gate", "failure")] }),
            ("the runs of ci.yml can't be read", changed { $0.runsRead = false }),
            ("the jobs of master's run can't be read", changed { $0.jobs = nil }),
            ("has no docs/releases/1.2.3.md", changed { $0.notes = nil }),
            ("docs/releases/1.2.3.md is empty", changed { $0.notes = "" }),
            ("docs/releases/1.2.3.md is empty", changed { $0.notes = " \n\t\n" }),
            ("still holds <!--", changed { $0.notes = "What is new. <!-- waits for a result -->\n" }),
            ("still holds <!--", changed { $0.notes = "<!-- nothing yet -->\n" }),
            ("has a release page already", changed { $0.pages = ["1.2.2", "1.2.3"] }),
            ("the release pages can't be read", changed { $0.pages = nil }),
        ]) private func `a stop says why, and makes no page`(_ words: String, world: World) throws {
            let release = try Release(world)

            #expect(release.code != 0, "\(release.output)")
            #expect(release.output.contains("::error::release: "), "\(release.output)")
            #expect(release.output.contains(words), "\(release.output)")
            #expect(!release.made, "\(release.calls)")
        }

        @Test func `a page GitHub refuses is a red run`() throws {
            let release = try Release(changed { $0.refuses = true })

            #expect(release.code != 0, "\(release.output)")
            #expect(release.output.contains("GitHub did not make the page"), "\(release.output)")
        }
    }
#endif
