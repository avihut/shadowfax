// Temporary, for V1.7: what a row and the list say of where they lie, beside what XCTest sees. Taken out once read.
import XCTest

@MainActor
extension ParityTaps {
    func testMeasuringWhereARowLies() {
        let file = NSTemporaryDirectory() + "measure.txt"
        try? FileManager.default.removeItem(atPath: file)
        let app = launched(["-TrailLogSlow", "YES"], environment: ["TRAIL_LOG_MEASURE": file])
        openByShake(app)
        let row = element(app, "menu.failLater"), bar = app.navigationBars["Debug"]
        var seen: [String] = []
        func look(_ step: String) {
            pause()
            let said = ((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").split(separator: "\n")
            seen.append("\(step): XCTest bar \(bar.frame.minY)..\(bar.frame.maxY), "
                + "row \(row.exists ? "\(row.frame.minY)..\(row.frame.maxY)" : "gone"), screen \(app.frame.maxY)")
            seen.append("   \(said.last { $0.hasPrefix("menu.failLater") } ?? "no line of the row")")
            seen.append("   \(said.last { $0.hasPrefix("list") } ?? "no line of the list")")
        }
        scroll(app, to: row)
        look("in sight")
        picture("measure-in-sight")
        for step in 1 ... 24 {
            if !row.exists || row.frame.maxY < bar.frame.minY {
                break
            }
            drag(app, from: 0.6, to: 0.57)
            look("up \(step)")
            if row.exists, row.frame.midY < bar.frame.maxY {
                picture("measure-\(step)")
            }
        }
        note("measure", seen.joined(separator: "\n"))
        note("measure-all", (try? String(contentsOfFile: file, encoding: .utf8)) ?? "nothing written")
    }
}
