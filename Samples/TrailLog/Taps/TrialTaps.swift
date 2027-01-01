// TRIAL on iOS 26.0, never merged: what the four tests of the small run need besides.
import notify
import XCTest

@MainActor
extension TrailLogTaps {
    /// A start of the app that is not the test's: on 26.0 the first one took minutes, and the first question asked of
    /// it failed. What goes wrong here is not held against the test.
    func throwaway() {
        continueAfterFailure = true
        XCTExpectFailure("a first start on a cold simulator", strict: false, failingBlock: {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            app.launch()
            _ = app.navigationBars["Trips"].waitForExistence(timeout: 120)
            app.terminate()
        })
        continueAfterFailure = false
    }

    var windowsFile: String {
        NSTemporaryDirectory() + "windows"
    }

    /// Keeps the app's own list of its windows, and what XCUITest sees in the windows it counts. Gives the list's
    /// first line, which counts the package's windows.
    @discardableResult
    func sayWindows(_ app: XCUIApplication, _ when: String) -> String {
        try? FileManager.default.removeItem(atPath: windowsFile) // an older answer is no answer
        notify_post("TrailLog.sayWindows")
        var answer = ""
        for _ in 1 ... 50 where answer.isEmpty {
            Thread.sleep(forTimeInterval: 0.1)
            answer = (try? String(contentsOfFile: windowsFile, encoding: .utf8)) ?? ""
        }
        note("windows-\(when)", "XCUITest counts \(app.windows.count)\n\(answer)")
        note("tree-\(when)", app.debugDescription)
        return String(answer.prefix { $0 != "\n" })
    }
}

/// TRIAL: counts the runs of the question's test, which are all made by one test process.
@MainActor
enum TrialQuestion {
    static var run = 0
}

@MainActor
extension XCTestCase {
    /// Where the menu's window notes its hit tests and touches (Sources/Shadowfax/MenuWindow.swift).
    var hitsFile: String {
        NSTemporaryDirectory() + "hits"
    }

    /// The tap that is to put the question away. Where it doesn't, two more are tried. One row of the job's table is
    /// written, and every note the window made during each tap. It ends red if the first tap left the question up.
    func tapBesideTheQuestion(_ app: XCUIApplication, at place: XCUICoordinate, confirm: XCUIElement, bar: CGRect) {
        let run = TrialQuestion.run
        var outcomes = ["-", "-", "-"]
        var views: [String] = []
        var gone = false
        // In the menu's title bar, left of the title and clear of the grabber: nothing there can be pressed.
        let inside = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: bar.minX + 60, dy: bar.midY))
        for (index, tap) in [("1st", place), ("2nd", place), ("inside", inside)].enumerated() where !gone {
            let (name, point) = tap
            try? FileManager.default.removeItem(atPath: hitsFile)
            let before = Date().timeIntervalSince1970
            point.tap()
            let after = Date().timeIntervalSince1970
            gone = confirm.waitForNonExistence(timeout: 5)
            let hits = (try? String(contentsOfFile: hitsFile, encoding: .utf8)) ?? ""
            let trips = app.navigationBars["Trips"].exists
            outcomes[index] = (gone ? "went" : "stayed") + (trips ? "" : ", TRIP OPENED")
            views.append("\(name): \(viewsHit(hits))")
            note("hits-run\(run)-\(name)", "tap from \(before) to \(after)\n\(hits.isEmpty ? "no note" : hits)")
            if index == 0 {
                picture("after-the-first-tap")
            }
        }
        let row = ["TRIAL-ROW", String(run)] + outcomes + [views.joined(separator: "; ")]
        note("row-run\(run)", row.joined(separator: "\t"))
        XCTAssertEqual(outcomes[0], "went", "the first tap beside the question")
    }

    /// For the table: what was returned to the asks that came with a touch, and whether a touch reached the window.
    private func viewsHit(_ hits: String) -> String {
        func field(_ name: String, _ line: Substring) -> String {
            line.split(separator: " ").first { $0.hasPrefix(name + "=") }.map { String($0.dropFirst(name.count + 1)) }
                ?? "?"
        }
        let lines = hits.split(separator: "\n")
        var asks = lines.filter { $0.contains(" ask event=0 ") }
        var seen: [String] = []
        if asks.isEmpty {
            // Better what was returned to any ask than nothing: the notes say which events they came with.
            asks = lines.filter { $0.contains(" ask ") }
            seen.append("no ask with a touch's event, of any")
        }
        for line in asks {
            let one = "\(field("returned", line)) (found \(field("found", line)), \(field("is", line)), "
                + "reachesApp \(field("reachesApp", line)))"
            if !seen.contains(one) {
                seen.append(one)
            }
        }
        let sent = lines.filter { $0.contains(" sent ") }
            .map { "\(field("phase", $0) == "0" ? "began" : field("phase", $0) == "3" ? "ended" : "cancelled") "
                + "on \(field("view", $0))"
            }
        return (asks.isEmpty ? "never asked" : seen.joined(separator: " + "))
            + ", touch " + (sent.isEmpty ? "never came" : sent.joined(separator: " "))
    }
}
