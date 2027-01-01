// A TRIAL THAT IS NEVER MERGED: the cases of the app's picture, one test each. Nothing is judged of the picture:
// the app writes out what each way of taking it gave, and the test attaches that.
import UniformTypeIdentifiers
import XCTest

@MainActor
extension ReportTaps {
    func testTrialOrdinary() {
        tried("ordinary")
    }

    func testTrialSheet() {
        tried("sheet", "-TrailLogOver", "sheet")
    }

    func testTrialAlert() {
        tried("alert", "-TrailLogOver", "alert")
    }

    func testTrialKeyboard() {
        tried("keyboard", "-TrailLogField", "YES") { app in
            type("abc", into: app.textFields["trips.field"], of: app)
        }
    }

    func testTrialPassword() {
        tried("password", "-TrailLogSecure", "YES") { app in
            type("abc", into: app.secureTextFields["trips.secure"], of: app)
        }
    }

    /// A low menu with the app live behind it: a row paints the app red, and the row's press takes the picture anew.
    func testTrialLowMenuAfterPainting() {
        tried("low", "-TrailLogPaint", "YES", "-TrailLogLow", "YES", open: { app in
            self.openByShake(app)
            self.element(app, "menu.paint").tap()
            self.pause()
            self.element(app, "menu.report").tap()
            XCTAssertTrue(self.element(app, "composer.send").waitForExistence(timeout: 20))
            self.pause()
        })
    }

    private func tried(
        _ name: String, _ arguments: String..., before: (XCUIApplication) -> Void = { _ in },
        open: ((XCUIApplication) -> Void)? = nil,
    ) {
        let folder = URL(filePath: "/tmp/trial-ways-\(name)")
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let app = launched(arguments, environment: ["TRIAL_WAYS_DIR": folder.path])
        before(app)
        picture("screen-\(name)")
        if let open {
            open(app)
        } else {
            openComposer(app)
        }
        element(app, "composer.part.1.open").tap()
        XCTAssertTrue(element(app, "part.picture").waitForExistence(timeout: 10))
        pause()
        picture("captured-\(name)")

        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.sorted() ?? []
        for file in files {
            let url = folder.appending(path: file)
            if file.hasSuffix(".txt") {
                let which = file.dropLast(4)
                note("ways-\(name)-\(which)", (try? String(contentsOf: url, encoding: .utf8)) ?? "unreadable")
            } else if let data = try? Data(contentsOf: url) {
                let attachment = XCTAttachment(data: data, uniformTypeIdentifier: UTType.png.identifier)
                attachment.name = "pixels-\(name)-\(file.dropLast(4))"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
        XCTAssertTrue(files.contains { $0.hasSuffix(".txt") }, "the app wrote no note")
    }
}
