// TRIAL on iOS 18, never merged: the menu's first and second opening, and the slider's short drag ten times on our row
// and ten times on a plain Slider in a plain List, each with the Mac's load. Nothing here holds the package to
// anything but that it ran: the numbers are in the notes.
import notify
import XCTest

@MainActor
final class TrialTaps: XCTestCase {
    func testTheFirstAndTheSecondOpening() {
        for (name, rows) in [("short", ["-TrailLogRows", "3"]), ("long", [])] {
            for launch in 1 ... 3 {
                let file = NSTemporaryDirectory() + "sheet-top"
                let app = launched(rows, environment: ["TRAIL_LOG_SHEET": file])
                for opening in 1 ... 2 {
                    let before = load()
                    openByShake(app)
                    try? FileManager.default.removeItem(atPath: file)
                    try? FileManager.default.removeItem(atPath: file + "-times")
                    notify_post("TrailLog.saySheet")
                    var answer = ""
                    for _ in 1 ... 50 where answer.isEmpty {
                        Thread.sleep(forTimeInterval: 0.1)
                        answer = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
                    }
                    let times = (try? String(contentsOfFile: file + "-times", encoding: .utf8)) ?? "no times"
                    note("opening-\(name)-\(launch)-\(opening)", "load \(before), then \(load()). \(times). \(answer)")
                    picture("opening-\(name)-\(launch)-\(opening)")
                    app.buttons["menu.close"].tap()
                    XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 20))
                }
                app.terminate()
            }
        }
    }

    func testTheShortDragTenTimesOnOurRow() {
        tenDrags("our-row", arguments: []) { app in
            openByShake(app)
            scroll(app, to: app.staticTexts["menu.mapNote"])
            return (app.sliders["menu.opacity"], app.staticTexts["menu.opacity.value"])
        }
    }

    func testTheShortDragTenTimesOnAPlainSlider() {
        tenDrags("plain-slider", arguments: ["-TrailLogPlainSlider", "YES"]) { app in
            (app.sliders["trial.slider"], app.staticTexts["trial.slider.value"])
        }
    }

    /// From 80% to 100%: 0.22 of the slider's width, as the red test on iOS 26.2 did it.
    private func tenDrags(
        _ name: String, arguments: [String],
        find: (XCUIApplication) -> (XCUIElement, XCUIElement),
    ) {
        var lines: [String] = []
        for run in 1 ... 10 {
            let app = launched(arguments)
            let (slider, value) = find(app)
            XCTAssertTrue(slider.waitForExistence(timeout: 20))
            pause()
            let before = value.label
            slider.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.5)).press(
                forDuration: 0.2,
                thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)),
            )
            let moved = says(value, "100%")
            lines.append("\(run): \(moved ? "moved" : "STAYED"), \(before) to \(value.label), load \(load())")
            if !moved {
                picture("\(name)-stayed-\(run)")
            }
            app.terminate()
        }
        note("drags-\(name)", lines.joined(separator: "\n"))
    }

    private func load() -> String {
        var loads = [0.0, 0.0, 0.0]
        getloadavg(&loads, 3)
        return loads.map { String(Int($0.rounded())) }.joined(separator: "/")
    }
}
