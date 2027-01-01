import UIKit
import XCTest

/// The composer, pressed by a finger: every control of it once, and the archive it makes looked into.
///
/// The tests read the app's temporary folder, which a test in the simulator can: nothing keeps one app's files from
/// another there.
final class ReportTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        removeReportFolders() // one left by a test that ended in the middle of a report would be taken for this one's
    }

    @MainActor
    func testAReportFromTheMenuIsShownWholeSharedAndLeavesNothing() throws {
        let app = launched("-TrailLogMarkedFile", "YES")
        let windows = app.windows.count
        openComposer(app)
        XCTAssertFalse(app.buttons["menu.close"].exists, "the menu has left")
        picture("composer")

        let words = element(app, "composer.words")
        words.tap()
        words.typeText("The map stays grey")

        // A picture and a list of lines, each opened whole.
        reveal(element(app, "composer.part.1.open"), in: app).tap()
        XCTAssertTrue(element(app, "part.picture").waitForExistence(timeout: 10))
        pause()
        picture("composer-picture-whole")
        back(app, from: "As captured")

        reveal(element(app, "composer.part.4.open"), in: app).tap()
        XCTAssertTrue(app.staticTexts["Thimble Ridge"].waitForExistence(timeout: 10))
        picture("composer-text-whole")
        back(app, from: "Trip names")

        let remove = reveal(element(app, "composer.part.3.remove"), in: app)
        remove.tap()
        XCTAssertTrue(remove.waitForNonExistence(timeout: 10))

        send(app)
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 30))
        try readArchive(message: "The map stays grey", titles: ["As captured", "Marked file", "Trip names"])

        // Closing the share sheet is no send: the report is still there, as it was.
        closeShareSheet(app)
        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "composer.part.3.open").exists, "what was removed stays removed")

        send(app)
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 30))
        pause() // for the sheet to come to rest
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Copy'")).firstMatch.tap()
        let done = element(app, "sent.done")
        XCTAssertTrue(done.waitForExistence(timeout: 20))
        picture("composer-sent")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 10))
        XCTAssertTrue(waitForNoReportFolders(), "nothing is left: \(reportFolders())")
        XCTAssertEqual(app.windows.count, windows)
    }

    @MainActor
    func testWithEveryPartRemovedThereIsNothingToSendUntilALineIsWrittenAndCancelLeavesNothing() {
        let app = launched()
        openComposer(app)

        for part in 1 ... 3 {
            let remove = reveal(element(app, "composer.part.\(part).remove"), in: app)
            remove.tap()
            XCTAssertTrue(remove.waitForNonExistence(timeout: 10))
        }
        let send = element(app, "composer.send")
        XCTAssertFalse(send.isEnabled)
        XCTAssertTrue(app.staticTexts["There is nothing to send yet. Write a line."].exists)
        picture("composer-nothing")

        let words = element(app, "composer.words")
        words.tap()
        words.typeText("a line")
        XCTAssertTrue(send.isEnabled)

        element(app, "composer.cancel").tap()
        XCTAssertTrue(send.waitForNonExistence(timeout: 10))
        XCTAssertTrue(waitForNoReportFolders(), "nothing is left: \(reportFolders())")
    }

    @MainActor
    func testAReportFromCodeHasItsWordsItsTextAndAPicture() {
        let app = launched("-TrailLogReport", "YES")
        app.buttons["trips.report"].tap()

        XCTAssertTrue(element(app, "composer.words").waitForExistence(timeout: 20))
        XCTAssertEqual(element(app, "composer.words").value as? String, "It stopped on this screen")
        reveal(element(app, "composer.part.2.open"), in: app).tap()
        XCTAssertTrue(app.staticTexts["trip: Otterglass Loop"].waitForExistence(timeout: 10))
        back(app, from: "Details")
        picture("composer-from-code")

        element(app, "composer.cancel").tap()
        XCTAssertTrue(element(app, "composer.cancel").waitForNonExistence(timeout: 10))
        XCTAssertTrue(waitForNoReportFolders(), "nothing is left: \(reportFolders())")
    }

    @MainActor
    func testAFileIsOpenedByTheSystemsPreview() {
        let app = launched("-TrailLogMarkedFile", "YES")
        openComposer(app)

        reveal(element(app, "composer.part.2.open"), in: app).tap()
        let done = app.buttons.matching(NSPredicate(format: "label IN {'Done', 'Close'}")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 20))
        pause()
        picture("composer-file-preview")
        done.tap()

        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 10))
    }

    @MainActor
    func testSendingCanBeStopped() {
        // A file large enough that packing it takes a while.
        let app = launched("-TrailLogLargePart", "YES")
        openComposer(app)
        XCTAssertTrue(reveal(element(app, "composer.part.2.open"), in: app).waitForExistence(timeout: 20))

        send(app)
        let stop = element(app, "sending.stop")
        XCTAssertTrue(stop.waitForExistence(timeout: 10))
        picture("composer-sending")
        stop.tap()

        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 10))
        pause()
        XCTAssertFalse(app.otherElements["ActivityListView"].exists, "nothing is handed over")
        element(app, "composer.cancel").tap()
        XCTAssertTrue(waitForNoReportFolders(), "nothing is left: \(reportFolders())")
    }

    @MainActor
    func testAReportThatCantBePackedSaysSoAndStays() throws {
        let app = launched()
        openComposer(app)
        XCTAssertTrue(reveal(element(app, "composer.part.3.open"), in: app).waitForExistence(timeout: 20))
        // The report's own copies, gone from under it.
        for folder in reportFolders() {
            let made = folder.appending(path: "made")
            for file in try FileManager.default.contentsOfDirectory(at: made, includingPropertiesForKeys: nil) {
                try FileManager.default.removeItem(at: file)
            }
        }

        send(app)
        let again = element(app, "notSent.tryAgain")
        XCTAssertTrue(again.waitForExistence(timeout: 20))
        picture("composer-not-sent")
        again.tap()
        XCTAssertTrue(again.waitForExistence(timeout: 20))

        element(app, "notSent.back").tap()
        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 10))
        element(app, "composer.cancel").tap()
        XCTAssertTrue(waitForNoReportFolders(), "nothing is left: \(reportFolders())")
    }

    /// An ending no row has shown is said as the menu closes, and "Report an issue" closes it: the ending and the
    /// composer come at once, and neither is lost.
    @MainActor
    func testAnEndingNoRowHasShownIsSaidOverTheComposerAndBothStay() {
        let app = launched("-TrailLogSlow", "YES", "-TrailLogFailAfter", "30")
        openByShake(app)
        app.buttons["menu.failLater"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "menu.failLater")
        let bar = app.navigationBars["Debug"]
        // All of the row just out of sight, and no further: the report's row, a little below it, has to stay.
        for _ in 1 ... 20 {
            if row.allElementsBoundByIndex.allSatisfy({ $0.frame.maxY < bar.frame.minY - 20 }) {
                break
            }
            drag(app, from: 0.6, to: 0.55)
        }
        Thread.sleep(forTimeInterval: 32) // past what the action takes
        element(app, "menu.report").tap()

        let ok = app.buttons["menu.failLater.alert.ok"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 20), "the ending is said")
        pause()
        picture("composer-under-an-ending")
        ok.tap()

        let words = element(app, "composer.words")
        XCTAssertTrue(words.waitForExistence(timeout: 20), "and the report is still there")
        words.tap()
        words.typeText("a line")
        XCTAssertEqual(words.value as? String, "a line")
        element(app, "composer.cancel").tap()
        XCTAssertTrue(waitForNoReportFolders(), "nothing is left: \(reportFolders())")
    }

    /// What the picture shows over a sheet, over an alert, with the keyboard up and of a password field is looked
    /// at, in the pictures: each screen, and beside it what the composer holds of it.
    @MainActor
    func testThePictureOverASheetAnAlertTheKeyboardAndAPasswordField() {
        for over in ["sheet", "alert", "keyboard", "password"] {
            let app = switch over {
            case "keyboard": launched("-TrailLogField", "YES")
            case "password": launched("-TrailLogSecure", "YES")
            default: launched("-TrailLogOver", over)
            }
            if over == "keyboard" || over == "password" {
                let field = over == "keyboard" ? app.textFields["trips.field"] : app.secureTextFields["trips.secure"]
                field.tap()
                field.typeText("abc")
            }
            picture("screen-\(over)")
            openComposer(app)
            element(app, "composer.part.1.open").tap()
            XCTAssertTrue(element(app, "part.picture").waitForExistence(timeout: 10))
            pause()
            picture("captured-\(over)")
            app.terminate()
        }
    }

    /// A row paints the app red behind the menu, and only a menu with the app live behind it takes the picture anew.
    @MainActor
    func testThePictureIsTheOpeningsAndInALiveMenuTheRowsPress() {
        XCTAssertFalse(capturedAfterPainting(launched("-TrailLogPaint", "YES"), name: "captured-ordinary"))
        XCTAssertTrue(
            capturedAfterPainting(launched("-TrailLogPaint", "YES", "-TrailLogLow", "YES"), name: "captured-live"),
        )
    }

    /// The number is in the test's notes. It is not judged here, since a busy runner would decide it.
    @MainActor
    func testHowLongTheOpeningTakesForTheReportsPicture() {
        let app = launched("-TrailLogStopwatch", "YES")
        var times: [String] = []
        for _ in 1 ... 3 {
            openByShake(app)
            let said = element(app, "menu.stopwatch")
            times.append("\(said.label) \(said.value as? String ?? "")")
            app.buttons["menu.close"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        }
        note("reports-at-the-opening", times.joined(separator: "\n"))
        XCTAssertTrue(times.allSatisfy { $0.contains(" ms") }, "\(times)")
    }
}

@MainActor
private extension ReportTaps {
    func openComposer(_ app: XCUIApplication) {
        openByShake(app)
        element(app, "menu.report").tap()
        XCTAssertTrue(element(app, "composer.send").waitForExistence(timeout: 20))
        pause() // for the sheet to come to rest, and the parts to be made
    }

    /// Send is off while a part is still being made.
    func send(_ app: XCUIApplication) {
        let send = element(app, "composer.send")
        let on = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: send)
        XCTAssertEqual(XCTWaiter.wait(for: [on], timeout: 30), .completed, "every part is made")
        send.tap()
    }

    /// Scrolls the report until `element` can be pressed.
    func reveal(_ element: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        for _ in 1 ... 6 {
            if element.exists, element.isHittable {
                break
            }
            app.swipeUp(velocity: .slow)
        }
        return element
    }

    func back(_ app: XCUIApplication, from title: String) {
        app.navigationBars[title].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["New report"].waitForExistence(timeout: 10))
    }

    func closeShareSheet(_ app: XCUIApplication) {
        let sheet = app.otherElements["ActivityListView"]
        pause() // for the sheet to come to rest
        // It comes as a floating panel with no close button: a tap outside it closes it.
        app.otherElements["PopoverDismissRegion"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 20))
    }

    /// Paints the app from its menu, reports, and says whether the middle of the picture is red.
    func capturedAfterPainting(_ app: XCUIApplication, name: String) -> Bool {
        openByShake(app)
        element(app, "menu.paint").tap()
        pause()
        element(app, "menu.report").tap()
        XCTAssertTrue(element(app, "composer.part.1.open").waitForExistence(timeout: 20))
        pause()
        element(app, "composer.part.1.open").tap()
        XCTAssertTrue(element(app, "part.picture").waitForExistence(timeout: 10))
        pause()
        picture(name)
        let isRed = isRedInTheMiddle(element(app, "part.picture"))
        app.terminate()
        return isRed
    }

    func isRedInTheMiddle(_ element: XCUIElement) -> Bool {
        guard let image = element.screenshot().image.cgImage,
              let middle = image.cropping(to: CGRect(x: image.width / 2, y: image.height / 2, width: 1, height: 1))
        else { return false }
        var pixel = [UInt8](repeating: 0, count: 4)
        pixel.withUnsafeMutableBytes { bytes in
            CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            )?.draw(middle, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return pixel[0] > 180 && pixel[1] < 120 && pixel[2] < 120
    }

    /// Reads the zip the share sheet was handed: the list in it, and that nothing in it says whose phone this is.
    /// The zip is kept with the test's results, for `tools/read-report`.
    func readArchive(message: String, titles: [String]) throws {
        let packings = try reportFolders().flatMap {
            try FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)
        }
        let zips = try packings.flatMap {
            try FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)
        }.filter { $0.pathExtension == "zip" }
        XCTAssertEqual(zips.count, 1, "\(zips)")
        let zip = try XCTUnwrap(zips.first)

        let kept = XCTAttachment(contentsOfFile: zip)
        kept.name = zip.lastPathComponent
        kept.lifetime = .keepAlways
        add(kept)

        let bytes = try Data(contentsOf: zip)
        let entries = try unzipped(bytes)
        let list = try XCTUnwrap(entries.first { $0.key.hasSuffix("/report.json") }?.value)
        let report = try XCTUnwrap(try JSONSerialization.jsonObject(with: list) as? [String: Any])
        XCTAssertEqual(report["message"] as? String, message)
        XCTAssertEqual(report["kind"] as? String, "issue")
        XCTAssertEqual((report["parts"] as? [[String: Any]])?.compactMap { $0["title"] as? String }, titles)
        XCTAssertEqual((report["system"] as? [String: String])?["name"], "iOS")

        // Named, so that a failure says which one without writing it into a log.
        let environment = ProcessInfo.processInfo.environment
        let host = environment["SIMULATOR_HOST_HOME"]
        let secrets: [(String, String?)] = [
            ("simulator's id", environment["SIMULATOR_UDID"]),
            ("simulator's name", environment["SIMULATOR_DEVICE_NAME"]),
            ("vendor id", UIDevice.current.identifierForVendor?.uuidString),
            ("host's name", ProcessInfo.processInfo.hostName),
            ("host user's home", host),
            ("host user's name", host.map { URL(filePath: $0).lastPathComponent }),
            ("the app's folder", packings.first?.pathComponents.dropLast(3).last),
            ("a file's side note", "trail-log-side-note"),
        ]
        XCTAssertGreaterThanOrEqual(secrets.count(where: { $0.1?.isEmpty == false }), 6)
        var found: [String] = []
        for (label, secret) in secrets {
            // A name of three letters would turn up by chance.
            guard let secret, secret.count > 3 else { continue }
            for (place, data) in [("the zip itself", bytes)] + entries.map({ ($0.key, Data($0.key.utf8) + $0.value) })
                where data.range(of: Data(secret.utf8)) != nil {
                found.append("\(label) in \(place)")
            }
        }
        XCTAssertEqual(found, [])
    }

    /// Every file in a zip without a comment, as the system writes it, unpacked, by its name.
    func unzipped(_ zip: Data) throws -> [String: Data] {
        func number(_ at: Int, _ bytes: Int) -> Int {
            (0 ..< bytes).reduce(0) { $0 + Int(zip[at + $1]) << (8 * $1) }
        }
        let end = zip.count - 22
        XCTAssertEqual(number(end, 4), 0x0605_4B50, "the zip's last record")
        var at = number(end + 16, 4)
        var files: [String: Data] = [:]
        for _ in 0 ..< number(end + 10, 2) {
            let method = number(at + 10, 2), packed = number(at + 20, 4), name = number(at + 28, 2)
            let local = number(at + 42, 4)
            let start = local + 30 + number(local + 26, 2) + number(local + 28, 2)
            let path = String(bytes: zip[at + 46 ..< at + 46 + name], encoding: .utf8) ?? ""
            let stored = zip.subdata(in: start ..< start + packed)
            if !path.hasSuffix("/") {
                files[path] = method == 0 ? stored : try (stored as NSData).decompressed(using: .zlib) as Data
            }
            at += 46 + name + number(at + 30, 2) + number(at + 32, 2)
        }
        return files
    }

    /// The folders reports are made in, in whichever app's temporary folder.
    nonisolated func reportFolders() -> [URL] {
        let manager = FileManager.default
        let apps = URL(filePath: NSHomeDirectory()).deletingLastPathComponent()
        let all = (try? manager.contentsOfDirectory(at: apps, includingPropertiesForKeys: nil)) ?? []
        return all.flatMap { app in
            let inside = try? manager.contentsOfDirectory(
                at: app.appending(path: "tmp"), includingPropertiesForKeys: nil,
            )
            return (inside ?? []).filter { $0.lastPathComponent.hasPrefix("shadowfax-") }
        }
    }

    func waitForNoReportFolders() -> Bool {
        for _ in 1 ... 20 {
            if reportFolders().isEmpty {
                return true
            }
            pause()
        }
        return false
    }

    nonisolated func removeReportFolders() {
        for folder in reportFolders() {
            try? FileManager.default.removeItem(at: folder)
        }
    }
}
