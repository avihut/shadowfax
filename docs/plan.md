# Plan

What gets built for Shadowfax, in what order, and what is done. The design is the spec: start from [`design/README.md`](design/README.md).

## How this file works

- A task is one line: an id, a box, what it delivers, where its design is, **You see:** what is new when it lands, and **Proof:** what the builder shows before it lands.
- **Every task ends in something you can run.** The sample app, Trail Log, is where each part first shows. A task that adds nothing you can see or do says why.
- A task is a few hours to a day of work for one builder. It is built on one branch named after its id, in its own daft worktree, and lands on `master` as one squash commit whose subject starts with the id.
- A task marked **full** takes the full lane in [`AGENTS.md`](../AGENTS.md): its tests and one review round come before it lands. Every other task takes the default lane: the gate passes, the sample app launches, and the review comes after.
- Versions 1 and 2 are cut into tasks. The lead cuts each later version from its unlocks before the last task of the one before it lands, so the builders never wait.
- Builders never edit this file. A builder puts its gaps and questions in its report, worded as lines for "Found while building". The coordinator adds them, ticks the box and moves the line to "Done" when the task lands.
- The lead changes this plan by sending the coordinator the new text. The coordinator commits it, so `master` has one writer.

## What you can do after each version

| After | You can |
| --- | --- |
| Version 1 | Shake the sample app on your iPhone and get its menu, and run one command that proves a store build holds none of Shadowfax, for each of the three ways to keep it out |
| Version 2 | Write a report on the phone: your words or your voice, the marked picture, more screenshots, files and the log, and hand it to the share sheet as one archive |
| Version 3 | Send that report to an email address, a web address or a GitHub repository, find it in the outbox when sending failed, and be offered a report after a screenshot or a crash |
| Version 4 | Open the menus of the owner's two apps built on Shadowfax, and point another developer at the public repository and its guide |

## Unlocks

The tangible things you get, in order. Tasks hang under them.

**Version 1: a menu that is not in the store build**

1. The package and its sample app build, check and test with one command each.
2. The sample app opens the menu on a shake and from its own code, with the app's own rows in it.
3. A store build holds none of it: three sample setups, and one check that reads the built app and fails when anything of Shadowfax is in it.
4. The second lock: linked but not started it does nothing, and it refuses to start in an App Store install unless the app says otherwise.
5. Rows that do things: actions that run, finish or fail, switches, sliders, values and screens of their own, down to the empty menu and the worst case.

**Version 2: a report from the phone**

6. A report is one archive that anything can read: a list of what it holds, a summary in plain text and the parts.
7. "Report an issue" opens the composer: the words, every part shown as itself, where it goes, and Send.
8. The picture of the screen can be marked, and a part of it blacked out for good.
9. The reporter adds to the report: another screenshot on the spot, a photo or a video, a file, and what the app offers. Code can add anything.
10. The reporter speaks: dictation becomes the words, and a voice note becomes a part. Both stay on the phone.
11. Diagnostics the app chose: its log read when asked for, the build and the device, slow animations.

**Version 3: reports reach the developer**

12. Destinations: email, a web address, GitHub issues, and any extension with one function.
13. A key comes from where the app says: typed once on the phone, provided by the app, or none on the phone.
14. A report that couldn't be sent waits in the outbox, protected, and is sent again only when the reporter says so.
15. A report is offered after a screenshot, at the launch after a crash, and when the app's own code raises one.
16. The menu also opens by a launch argument or a link, and switches the app's own gated features.

**Version 4: the two apps, and everyone else**

17. The first app's debug menu runs on Shadowfax, and its reports become issues in its own repository.
18. The second app's menu runs on Shadowfax, right to left, at its low height.
19. A guide: adding it, the three ways to keep it out, writing an extension, the report's format.
20. A first tagged version.

**After that**, and not planned here: the Android counterpart, a sealed (encrypted) archive, and more ready-made destinations. Feedback from customers in a store app stays the app's own work.

## Flow

What has to land before a task can start.

- V1.2 after V1.1
- V1.3 after V1.2
- V1.4 after V1.3: it turns the check on the second lock
- V1.5 after V1.2, beside V1.3 and V1.4. It edits only `Sources/Shadowfax/Rows/` and the sample app's `Menu/` folder
- V2.1 after V1.1. It is plain logic with tests on macOS, so it may start while version 1 is still being built
- V2.2 after V2.1, V1.3 and V1.5
- V2.3 and V2.4 after V2.2, side by side: `Picture/` and `Adding/`
- V2.5 after V2.4: both add to the composer's bar
- V2.6 after V2.2, beside V2.3 and V2.4: its own product

## Staffing

Accepted by the owner on 30 December 2026 ("It stands").

- The lead (the session the owner talks to) keeps the design, cuts the versions and answers for the owner when the owner is away.
- The coordinator starts builders, watches them, lands their branches and builds nothing itself. It runs on Opus.
- Builders are Claude on Sonnet, one per worktree. V1.1, V1.2 and V1.3 are built one at a time: they set the package's shape. After that at most two builders at once, because the Mac they run on is shared with other projects' builds.
- The reviewer is the other vendor, through cahoots. If that fails, a fresh Claude session on Opus that only reads.
- Each task gets one Herdr space nested under "Shadowfax". The builder and the reviewer are tabs in it.
- Moving the owner's apps onto Shadowfax (version 4) is done by those apps' own builders. Nobody from this project works in their repositories.

## Version 1: a menu that is not in the store build

- [ ] V1.1: **Project and shell** (full: it creates every gate file). `Package.swift` with the product `Shadowfax` and its test target, for iOS 26 and for macOS so that logic tests need no simulator. `mise.toml` with `check` (format and lint), `build`, `test`, `sim` and `secrets`. `daft.yml` with the hooks and the gate before a merge, modelled on the local repo `machine.md` names. The sample app Trail Log under `Samples/TrailLog`, written by XcodeGen, with a few screens of sample trips and nothing of Shadowfax in it yet. `Config/Local.example.xcconfig` as the template for the ignored local file. **You see:** `mise run sim` opens Trail Log in a simulator named for this project. **Proof:** the three gate commands with their results, and a screenshot the builder looked at.
- [ ] V1.2: **The menu opens.** The app creates one value, `Shadowfax { Shake(); Rows { … } }`, and attaches it to its root view, as in the design page's smallest sketch. A shake opens a sheet titled "Debug" unless the app gives a title, with the app's own SwiftUI rows, in the app's tint. `menu.open()` opens it from code. With no trigger listed, only code opens it. Design: boards Main, Menu-one-row, Menu-no-rows. Dark, the largest text size and right to left hold. A test shows that nothing of the package is scheduled, observed or polled while the menu is closed. **You see:** shake Trail Log and get its menu. **Proof:** each control pressed once by a real tap.
- [ ] V1.3: **Out of the store build: three ways and the check** (full). Trail Log in three setups: a second app target that alone links the package; one target that links it in the test configuration only; and linked in every configuration behind the app's own compile flag. `mise run absent` builds each setup's store configuration and reads the finished app: what it links, its symbols, its strings and its resources. It fails when anything of Shadowfax is there, and prints what it found. The design page says what "absent" means and what the third way may leave. Guide: `docs/keeping-it-out.md`. **You see:** one command and its verdict for each of the three. **Proof:** the command's output, and a run with the package left in on purpose that fails.
- [ ] V1.4: **The second lock** (full). Linked but never started, the package does nothing: no code at load, no method swapping, nothing in the app's Info.plist. Started in an App Store install it refuses, unless the app passed its own answer. The builder finds how an App Store install can be told from a development, ad hoc or TestFlight one, says what was proven on which kind of install and what could not be, and the check from V1.3 gains the list of parts a store build may hold. **You see:** the sample's third setup starts in a test build and stays shut in a store configuration. **Proof:** the table of install kinds, each marked proven or not, with how.
- [ ] V1.5: **Rows that do things.** Ready-made rows an app can use beside its own: an action that shows running, done and failed; a switch; a slider with its value; a value that can be copied; a row that opens a screen of its own; sections with a heading and a note. Design: boards Action-running, Action-done, Action-failed, Menu-large-text, Menu-worst, and a low sheet with the app live behind it, which has no board here. **You see:** Trail Log's menu with one of each. **Proof:** each control pressed once, and the worst-case board rebuilt in the sample and looked at.

**Version 1 ends** when V1.1 to V1.5 have landed. The coordinator then writes "Version 1 is ready to play", with the command and three things to try.

## Version 2: a report from the phone

- [ ] V2.1: **The report and its archive** (full). The draft a report is built in, its parts (a picture, text, a file, a recording, the app's own values), each either attached from the start or only offered, and the archive: one file that lists everything, a short summary in plain text, and the parts, packed as a zip with no third-party code. No id of the device or the person goes in. `tools/read-report` prints an archive on a Mac. Guide: `docs/report-format.md`. **You see:** nothing on the phone yet: the reader prints a report made by a test. **Proof:** tests on macOS, a made archive opened by the system's own unzip.
- [ ] V2.2: **The composer.** A new product, `ShadowfaxReports`. "Report an issue" in the menu, and `menu.report(…)` from code, open the composer: the words, every part shown as itself with a way to remove it, the total size, where it goes, and Send. The picture of the screen is taken when the trigger fires, before the sheet covers it. The only destination yet is the share sheet. Design: boards Report, Report-whole, Report-new, Report-nothing, Report-many, Sending, Sent, Not-sent. **You see:** write a report in Trail Log and AirDrop it to your Mac. **Proof:** each control pressed once, and the archive read back by `tools/read-report`.
- [ ] V2.3: **Marking the picture** (full: what is blacked out must be gone). A tap on a picture opens it: draw on it, black out a part, undo, and remove the picture. A blacked-out area is replaced in the picture itself, so nothing lies beneath it. Design: boards Picture, Picture-plain. **You see:** mark and cover a part of the screenshot before sending. **Proof:** a test that reads the saved picture's pixels under the covered area.
- [ ] V2.4: **Adding to a report.** The composer's bar: another screenshot taken on the spot while the report steps aside, a photo or a video from the library through the system's picker, a file, and what the app offers. An extension says for each thing whether it is attached from the start or only offered. Every part opens in full. Design: boards Add, Capture, Item-log, Item-build. **You see:** a second screenshot, a video and Trail Log's own offered parts in one report. **Proof:** each control pressed once, and no permission prompt for the library.
- [ ] V2.5: **Speaking.** Dictation turns speech into the report's words on the phone, and a voice note becomes a part that can be played and removed, with its text when the phone can make one. Both need the app to state why it uses the microphone, and both are absent when it doesn't. Design: boards Dictate, Voice. **You see:** dictate a report and add a voice note. **Proof:** run on a real iPhone or said plainly that it wasn't, since a simulator has no microphone worth trusting.
- [ ] V2.6: **Diagnostics.** A new product, `ShadowfaxDiagnostics`, that depends on the core alone: the app's own log read when asked for and never before, the build and the device, and slow animations. Each also offers itself to a report. Design: boards Logs, Logs-none, Logs-no-match, and the table in the design page. **You see:** Trail Log's log in the menu, and in a report. **Proof:** each control pressed once, and a test that no log is read while the screen is closed.

**Version 2 ends** when V2.1 to V2.6 have landed and a report written on your iPhone opens on your Mac.

## Version 3: reports reach the developer

Cut by the lead from unlocks 12 to 16 before version 2's last task lands. The safeguards for a key that ships inside a build are settled with the owner before the GitHub destination is cut (Decisions, D2).

## Version 4: the two apps, and everyone else

Cut by the lead from unlocks 17 to 20, with the leads of the two apps.

## Decisions for the owner

- D1: **The repository on GitHub.** Settled on 30 December 2026: created, and public from the start.
- D2: **A key inside a build.** Before the GitHub destination: which rights such a key may have, the branch rule that keeps `master` closed to it, and that no automated build starts from a branch it pushes.
- D3: **A real iPhone.** Shake, dictation and the voice note are only half proven in a simulator. Version 1's end needs the sample app on the owner's phone, which needs the owner's local signing file.

## Back-fix

Findings of reviews that didn't block. Each is fixed in the production pass or when its file is next opened.

## Found while building

Gaps and questions builders met. The coordinator adds them from the builders' reports.

## Done
