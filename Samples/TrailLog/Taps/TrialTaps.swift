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
