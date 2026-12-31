import XCTest

/// The second menu and what an app with a menu of its own needs. A class of their own, so that they run in a job
/// beside the others (tools/taps-part.sh).
final class ParityTaps: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }
}

@MainActor
extension ParityTaps {
    /// At the lowest height the app is live behind the sheet, a scroll scrolls the menu, and only the grabber makes it
    /// taller. Not above that height, and not under a question, is the app reached.
    func testALowMenuScrollsAndItsGrabberMakesItTaller() {
        let app = launched("-openDebugMenu", "YES")
        let close = app.buttons["menu.close"], trip = app.buttons["trips.row.1"]
        XCTAssertTrue(close.waitForExistence(timeout: 10), "the launch argument opens it")
        XCTAssertTrue(app.navigationBars["Trail tools"].exists)
        pause()
        let top = close.frame.minY
        XCTAssertGreaterThan(top, app.frame.height * 0.35)
        XCTAssertTrue(trip.exists && trip.isHittable, "the app is live behind it")
        picture("tools-low")

        let ask = app.buttons["tools.startOver"]
        scroll(app, to: ask, from: 0.9, to: 0.65)
        XCTAssertEqual(close.frame.minY, top, accuracy: 2, "a scroll made it taller")
        picture("tools-low-scrolled")

        ask.tap()
        let confirm = app.buttons["tools.startOver.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(trip.exists, "the app is reached under a question")
        app.navigationBars["Trail tools"].tap() // beside the question, which puts it away
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        XCTAssertTrue(trip.waitForExistence(timeout: 5))

        pullUp(app, "Trail tools")
        XCTAssertLessThan(close.frame.minY, app.frame.height * 0.2)
        XCTAssertFalse(trip.exists, "the app is reached above the lowest height")
        picture("tools-pulled-up")
    }

    func testBuildAndDeviceIsCopiedSaysSoAndTheAppsOwnLookReachesTheRows() {
        let app = launched("-openDebugMenu", "YES", "-TrailLogPaste", "YES")
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        pullUp(app, "Trail tools")

        XCTAssertTrue(says(element(app, "menu.build.version"), "1.0.0"))
        XCTAssertTrue(says(element(app, "menu.build.number"), "1"))
        XCTAssertTrue(says(element(app, "menu.build.model"), "iPhone"))
        XCTAssertTrue(element(app, "menu.build.system").exists)
        picture("tools-build")

        let copy = app.buttons["menu.build.copy"]
        XCTAssertEqual(copy.label, "Copy build and device")
        copy.tap()
        XCTAssertTrue(says(copy, "Copied"), copy.label)
        picture("tools-copied")
        let back = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == 'Copy build and device'"),
            object: copy,
        )
        XCTAssertEqual(XCTWaiter.wait(for: [back], timeout: 8), .completed)

        let paste = app.buttons["menu.paste"]
        paste.tap()
        XCTAssertTrue(says(paste, "Version: 1.0.0"), paste.label)
        XCTAssertTrue(says(paste, "Build: 1"), paste.label)
        XCTAssertTrue(says(paste, "App: Trail Log"), paste.label)

        let wrapped = element(app, "tools.wrapped")
        scroll(app, to: wrapped)
        XCTAssertTrue(says(wrapped, "On"), wrapped.label)
    }

    /// The switches are kept across a launch: the screens follow one, and every window the other, the menu's own too,
    /// which opens later. One reset puts both back.
    func testKeptSwitchesLastAcrossALaunchAndOneResetPutsThemBack() {
        turnSlowAnimationsOffShouldThisFail()
        let arguments = ["-openDebugMenu", "YES", "-TrailLogSpeeds", "YES"]
        var app = launched(arguments)
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        pullUp(app, "Trail tools")
        let speeds = app.buttons["tools.speeds"]
        speeds.tap()
        XCTAssertFalse(speeds.label.contains("0.1"), speeds.label)

        flip(app.switches["menu.slowAnimations"])
        speeds.tap()
        XCTAssertTrue(isSlowed(speeds), speeds.label)
        let markers = app.switches["tools.markers"]
        scroll(app, to: markers)
        flip(markers)
        XCTAssertTrue(says(markers, "1"))

        app.terminate()
        app = launched(arguments)
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 60))
        pause()
        pullUp(app, "Trail tools")
        app.buttons["tools.speeds"].tap()
        XCTAssertTrue(isSlowed(app.buttons["tools.speeds"]), app.buttons["tools.speeds"].label)
        picture("tools-slowed")

        let reset = app.buttons["menu.reset"]
        scroll(app, to: reset)
        reset.tap()
        let confirm = app.buttons["menu.reset.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 30))
        picture("tools-reset-question")
        confirm.tap()
        XCTAssertTrue(says(reset, "Done"), reset.label)

        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 30))
        XCTAssertFalse(app.buttons["trips.row.1"].label.contains("Flagged"), app.buttons["trips.row.1"].label)
        app.buttons["trips.openTools"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 30))
        pause()
        pullUp(app, "Trail tools")
        app.buttons["tools.speeds"].tap()
        XCTAssertFalse(app.buttons["tools.speeds"].label.contains("0.1"), app.buttons["tools.speeds"].label)
        XCTAssertTrue(says(app.switches["menu.slowAnimations"], "0"))
    }

    /// The speed of a window's layer is what slow animations sets. How far that reaches into an animation of
    /// SwiftUI's own, only the screen says: it is noted, with the switch on and off, to be read.
    func testHowFarSlowAnimationsHoldsBackAnAnimationOfTheAppsOwn() {
        turnSlowAnimationsOffShouldThisFail()
        var lines: [String] = []
        // On first, so that the second round leaves it off again.
        for isSlow in [true, false] {
            let app = launched("-openDebugMenu", "YES", "-TrailLogGlide", "YES")
            XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 60))
            pause()
            pullUp(app, "Trail tools")
            let slow = app.switches["menu.slowAnimations"]
            if (slow.value as? String == "1") != isSlow {
                flip(slow)
            }
            XCTAssertTrue(says(slow, isSlow ? "1" : "0"))
            app.buttons["menu.close"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 60))

            let track = element(app, "trips.glideTrack").frame, width = app.frame.width
            app.buttons["trips.glide"].tap()
            Thread.sleep(forTimeInterval: 7) // past the two seconds before it sets off and the four it takes
            lines.append("slow animations \(isSlow ? "on" : "off"): the square has come "
                + "\(howFarAcross(track, screenWidth: width)) percent of its way, 5 seconds after it set off")
            picture("glide-\(isSlow ? "slowed" : "usual")")
        }
        note("glide", lines.joined(separator: "\n"))
    }

    func testAScreenFollowsAKeptSwitchWhileItIsUp() {
        let app = launched("-openDebugMenu", "YES")
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
        pause()
        let trip = app.buttons["trips.row.1"]
        XCTAssertFalse(trip.label.contains("Flagged"), trip.label)
        let markers = app.switches["tools.markers"]
        scroll(app, to: markers, from: 0.9, to: 0.65)

        flip(markers)

        // With the app live behind the low sheet, its list is seen to follow while the menu is up.
        XCTAssertTrue(says(trip, "Flagged"), trip.label)
        picture("tools-markers-behind")
        flip(markers)
        XCTAssertFalse(says(trip, "Flagged"), trip.label)
    }

    /// Each closes the menu and then makes the app's screens anew: from a question that is still closing, and from a
    /// sheet of a row's that is.
    func testTheMenuClosesAndThenTheAppStartsItsScreensOver() {
        let app = launched()
        for way in ["question", "sheet"] {
            app.buttons["trips.row.3"].tap()
            XCTAssertTrue(app.navigationBars["Quillwort Marsh"].waitForExistence(timeout: 5))
            app.buttons["trips.openTools"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
            pause()
            pullUp(app, "Trail tools")
            let start = app.buttons[way == "question" ? "tools.startOver" : "tools.sheet"]
            scroll(app, to: start)
            start.tap()
            let go = app.buttons[way == "question" ? "tools.startOver.confirm" : "sheet.startOver"].firstMatch
            XCTAssertTrue(go.waitForExistence(timeout: 5))

            go.tap()

            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10), way)
            XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 10), way)
            picture("started-over-from-a-\(way)")
        }
        // The app is all there after it: its button opens the menu again.
        app.buttons["trips.openTools"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 10))
    }

    func testAShakeIsHeldOffOnAScreenButNotUnderWhatLiesOverIt() {
        let app = launched()
        let close = app.buttons["menu.close"]
        app.buttons["trips.row.3"].tap()
        XCTAssertTrue(app.navigationBars["Quillwort Marsh"].waitForExistence(timeout: 5))
        shake()
        XCTAssertFalse(close.waitForExistence(timeout: 3), "held off on a trip's page")

        app.buttons["trip.note"].tap()
        XCTAssertTrue(app.buttons["note.done"].waitForExistence(timeout: 5))
        openByShake(app)
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        app.buttons["note.done"].tap()
        XCTAssertTrue(app.buttons["note.done"].waitForNonExistence(timeout: 5))
        shake()
        XCTAssertFalse(close.waitForExistence(timeout: 3), "held off again once the sheet is gone")

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 5))
        openByShake(app)

        for over in ["alert", "cover"] {
            let held = launched("-TrailLogHeld", "YES", "-TrailLogOver", over)
            openByShake(held)
        }
        let held = launched("-TrailLogHeld", "YES")
        shake()
        XCTAssertFalse(held.buttons["menu.close"].waitForExistence(timeout: 3))
    }

    /// Trail Log's own words for its rows and for the package's, in Hebrew, which reads right to left.
    func testTheMenuSpeaksTheAppsLanguageRightToLeft() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(he)", "-AppleLocale", "he_IL", "-openDebugMenu", "YES"]
        app.launch()
        let close = app.buttons["menu.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 30))
        pause()
        XCTAssertLessThan(close.frame.midX, app.frame.midX)
        XCTAssertTrue(app.navigationBars["כלי שביל"].exists)
        pullUp(app, "כלי שביל")

        // The package's words are the app's, and the app's identifiers are as it wrote them.
        XCTAssertEqual(app.buttons["menu.build.copy"].label, "העתקת הגרסה והמכשיר")
        picture("tools-right-to-left")
        let markers = app.switches["tools.markers"]
        scroll(app, to: markers)
        XCTAssertTrue(says(markers, "דגל לכל טיול"), markers.label)
        picture("tools-right-to-left-rows")
    }

    /// The longest the main thread stands still while the long menu is scrolled from top to bottom, and the same for
    /// its rows in a plain list of the app's own. Both are noted, to be compared: a slow Mac slows both.
    func testScrollingTheLongMenuBesideAPlainList() {
        let app = launched("-TrailLogStalls", "YES")
        let stalls = app.buttons["trips.stalls"]
        func scrolled() -> String {
            pause()
            stalls.tap() // what was before the scroll is not asked about
            return stalls.label
        }
        func swipes(_ app: XCUIApplication) {
            for _ in 1 ... 5 {
                drag(app, from: 0.85, to: 0.2)
            }
        }

        var lines: [String] = []
        for round in 1 ... 2 {
            _ = scrolled()
            openByShake(app)
            swipes(app)
            app.buttons["menu.close"].tap()
            XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
            lines.append("round \(round), the menu: \(scrolled())")

            app.buttons["trips.plain"].tap()
            XCTAssertTrue(app.buttons["plain.done"].waitForExistence(timeout: 10))
            pause()
            swipes(app)
            app.buttons["plain.done"].tap()
            XCTAssertTrue(app.buttons["plain.done"].waitForNonExistence(timeout: 10))
            lines.append("round \(round), the plain list: \(scrolled())")
        }
        note("stalls", lines.joined(separator: "\n"))
    }

    /// A range of no length, which an app's values can come to by themselves, is a row like any other.
    func testASliderWithARangeOfNoLengthDoesNotStopTheApp() {
        let app = launched("-TrailLogFlatSlider", "YES")
        openByShake(app)

        XCTAssertTrue(app.staticTexts["menu.flat.value"].waitForExistence(timeout: 5))
        picture("flat-slider")
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
    }
}

/// How these tests move about and read the screen.
@MainActor
extension XCTestCase {
    /// Pulls the sheet up by its bar, where the grabber is.
    func pullUp(_ app: XCUIApplication, _ title: String) {
        let bar = app.navigationBars[title]
        bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).press(
            forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)),
        )
        pause()
    }

    /// Down a low menu, by a drag that stays inside it.
    func scroll(_ app: XCUIApplication, to element: XCUIElement, from: Double, to: Double) {
        // It stops at the first yes: a `for … where` would ask all 20 times, and drag only on a no.
        for _ in 1 ... 20 {
            if element.exists, element.isHittable {
                break
            }
            drag(app, from: from, to: to)
        }
        XCTAssertTrue(element.isHittable, "\(element) is not on the screen")
    }

    /// A kept switch outlives its test: with slow animations left on, every test after it would crawl.
    func turnSlowAnimationsOffShouldThisFail() {
        addTeardownBlock { @MainActor in
            guard self.testRun?.hasSucceeded == false else { return }
            let app = self.launched("-openDebugMenu", "YES")
            XCTAssertTrue(app.buttons["menu.close"].waitForExistence(timeout: 60))
            self.pause()
            self.pullUp(app, "Trail tools")
            let slow = app.switches["menu.slowAnimations"]
            if slow.value as? String == "1" {
                self.flip(slow)
            }
        }
    }

    /// Every window's speed is a tenth.
    func isSlowed(_ speeds: XCUIElement) -> Bool {
        let read = speeds.label.split(separator: " ").dropFirst()
        return !read.isEmpty && read.allSatisfy { $0 == "0.1" }
    }

    /// The image's pixels from black, 0, to white, row by row from the top.
    func grays(_ image: CGImage) -> [UInt8] {
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBytes { bytes in
            CGContext(
                data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue,
            )?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }

    /// How far the black square has come along the white track, in hundredths of its way, as the screen shows it
    /// now, taken of the whole screen. Minus one where the square is not seen.
    func howFarAcross(_ track: CGRect, screenWidth: CGFloat) -> Int {
        guard let screen = XCUIScreen.main.screenshot().image.cgImage else { return -1 }
        let scale = CGFloat(screen.width) / screenWidth
        let line = CGRect(x: track.minX * scale, y: track.midY * scale, width: track.width * scale, height: 1)
        guard let row = screen.cropping(to: line), let first = grays(row).firstIndex(where: { $0 < 60 }) else {
            return -1
        }
        // The square is 20 points of the track's 220.
        return Int((CGFloat(first) / scale / (track.width - 20) * 100).rounded())
    }

    /// Whether the text drawn in `element` ends, at its right, in a mark that stands only in the upper part of the
    /// line, such as a degree sign, and begins with one that reaches its foot.
    func endsInASmallSign(_ element: XCUIElement) -> Bool {
        guard let image = element.screenshot().image.cgImage else { return false }
        let width = image.width, height = image.height
        let pixels = grays(image)
        // The first pixel is the row's own background.
        let ink = (0 ..< width * height).filter { abs(Int(pixels[$0]) - Int(pixels[0])) > 60 }
        let columns = ink.map { $0 % width }, lines = ink.map { $0 / width }
        guard let left = columns.min(), let right = columns.max(), let top = lines.min(), let foot = lines.max(),
              right > left
        else { return false }
        func lowest(_ columns: ClosedRange<Int>) -> Int {
            ink.filter { columns.contains($0 % width) }.map { $0 / width }.max() ?? 0
        }
        let edge = (right - left) / 6
        let middle = top + (foot - top) * 3 / 4
        return lowest(left ... left + edge) > middle && lowest(right - edge ... right) < middle
    }
}
