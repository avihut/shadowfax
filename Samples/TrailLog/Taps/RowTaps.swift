import XCTest

/// The ready-made rows, and SwiftUI's own in the menu.
@MainActor
extension TrailLogTaps {
    func testAnActionEndsDoneOrFailedAndAsksWhatIsTrueThen() {
        let app = launched()
        openByShake(app)

        // The app's name is over its loose rows, and what destroys something keeps clear of what doesn't.
        XCTAssertTrue(app.staticTexts["Trail Log"].exists)
        let export = app.buttons["menu.export"], totals = app.buttons["menu.tripTotals"]
        let remove = app.buttons["menu.removeAllTrips"]
        XCTAssertGreaterThan(remove.frame.minY - totals.frame.maxY, totals.frame.minY - export.frame.maxY + 20)
        picture("menu-ready-rows")

        let share = app.buttons["menu.export.share"]
        export.tap()
        XCTAssertTrue(share.waitForExistence(timeout: 15))
        XCTAssertTrue(says(export, "Export ready"))
        picture("action-done")

        remove.tap()
        app.buttons["menu.removeAllTrips.confirm"].firstMatch.tap()
        XCTAssertTrue(says(remove, "0"))
        export.tap()
        let retry = app.buttons["menu.export.retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        XCTAssertTrue(says(element(app, "menu.export"), "Couldn’t export"))
        XCTAssertTrue(app.staticTexts["There are no trips to export."].exists)
        picture("action-failed")

        // The question is worded when it is asked: there are no trips now.
        app.buttons["menu.startOver"].tap()
        let confirm = app.buttons["menu.startOver.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Replace 0 trips with the samples?"].exists)
        picture("action-question")
        confirm.tap()
        XCTAssertTrue(says(remove, "5"))

        retry.tap()
        XCTAssertTrue(share.waitForExistence(timeout: 15))
        XCTAssertTrue(says(export, "Export ready"))
        app.buttons["menu.startOver"].tap()
        XCTAssertTrue(app.staticTexts["Replace 5 trips with the samples?"].waitForExistence(timeout: 5))
    }

    /// Each control of the map's sections is pressed once, and what it did is looked at.
    func testASwitchSlidersAndAPickerAndTheNoteThatFollowsThem() {
        let app = launched()
        openByShake(app)
        let tilt = app.sliders["menu.tilt"], width = app.sliders["menu.lineWidth"]
        let opacity = app.sliders["menu.opacity"]
        let tiltValue = app.staticTexts["menu.tilt.value"], widthValue = app.staticTexts["menu.lineWidth.value"]
        let opacityValue = app.staticTexts["menu.opacity.value"]
        let note = app.staticTexts["menu.mapNote"], route = app.switches["menu.drawRoute"]

        // A list holds nothing for what is off the screen. With the note under them on it, so are the sliders.
        scroll(app, to: note)
        flip(route)
        XCTAssertTrue(says(note, "The route is not drawn."))
        XCTAssertFalse(tilt.isEnabled)
        picture("menu-map-off")
        flip(route)
        XCTAssertTrue(says(note, "Style: Line"))
        XCTAssertTrue(tilt.isEnabled)

        XCTAssertEqual(tiltValue.label, "12°")
        drag(tilt, from: 12.0 / 45, to: 1)
        XCTAssertTrue(says(tiltValue, "45°"), tiltValue.label)
        XCTAssertEqual(widthValue.label, "1.50")

        drag(width, from: 0.4, to: 1)
        XCTAssertTrue(says(widthValue, "3.00"), widthValue.label)
        // Back to the app's own default, which reads as itself.
        drag(width, from: 0.95, to: 0.4)
        XCTAssertTrue(says(widthValue, "1.50"), widthValue.label)

        XCTAssertEqual(opacityValue.label, "80%")
        drag(opacity, from: 0.78, to: 1)
        XCTAssertTrue(says(opacityValue, "100%"), opacityValue.label)
        XCTAssertEqual(tiltValue.label, "45°")

        let dots = element(app, "menu.style.dots")
        scroll(app, to: dots)
        dots.tap()
        XCTAssertTrue(says(note, "Style: Dots"))
        picture("menu-map-section")
    }

    func testAScreenOfItsOwnAndARowThatIsOffWithItsReason() {
        let app = launched()
        openByShake(app)

        app.buttons["menu.tripTotals"].tap()
        XCTAssertTrue(app.navigationBars["Trip totals"].waitForExistence(timeout: 5))
        picture("screen-of-its-own")
        app.navigationBars["Trip totals"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Debug"].waitForExistence(timeout: 5))

        app.buttons["menu.removeAllTrips"].tap()
        app.buttons["menu.removeAllTrips.confirm"].firstMatch.tap()

        let bringBack = app.buttons["menu.bringBack"]
        scroll(app, to: bringBack)
        XCTAssertTrue(bringBack.isEnabled)
        picture("row-on-with-its-reason")
        bringBack.tap()
        XCTAssertTrue(says(bringBack, "No trip was removed"))
        XCTAssertFalse(bringBack.isEnabled)
        picture("row-off-with-its-reason")
    }

    func testALongPressCopiesTheValueItIsOn() {
        let app = launched("-TrailLogPaste", "YES")
        openByShake(app)

        // What the pasteboard holds before, so that a version left there can't pass for this copy.
        let before = app.buttons["menu.paste"]
        before.tap()
        XCTAssertTrue(says(before, "Pasted: not the version"), before.label)

        let version = element(app, "menu.version")
        scroll(app, to: version)
        version.press(forDuration: 1.2)
        let copy = app.buttons["menu.copy"]
        XCTAssertTrue(copy.waitForExistence(timeout: 5))
        picture("copy")
        copy.tap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: 5))

        // Opened again, the menu is at its top, where the row that reads the pasteboard is.
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        openByShake(app)
        let paste = app.buttons["menu.paste"]
        paste.tap()
        XCTAssertTrue(says(paste, "Pasted: 1.0.0 (1)"), paste.label)
    }

    func testALowSheetLeavesTheAppLiveBehindIt() {
        let app = launched()
        openByShake(app)

        let low = app.switches["menu.low"]
        scroll(app, to: low)
        flip(low)
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        openByShake(app)

        XCTAssertGreaterThan(app.buttons["menu.close"].frame.minY, app.frame.height * 0.4)
        app.buttons["trips.row.3"].tap()
        XCTAssertTrue(app.navigationBars["Quillwort Marsh"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["menu.close"].exists)
        picture("menu-low-sheet-app-live")
        // Dragged up by its bar, it goes to a higher one.
        let lowest = app.buttons["menu.close"].frame.minY
        app.navigationBars["Debug"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)))
        pause()
        XCTAssertLessThan(app.buttons["menu.close"].frame.minY, lowest - 100)
        picture("menu-low-sheet-dragged-up")
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
    }

    func testWhatTheAppDoesToItsOwnViewsIsNotDoneToTheMenu() {
        // Not `launched`: the redaction under test hides the title it waits for.
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-TrailLogDisabled", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["trips.row.1"].waitForExistence(timeout: 30))
        openByShake(app)

        XCTAssertTrue(app.buttons["menu.loadSampleTrips"].isEnabled)
        XCTAssertTrue(app.staticTexts["Redacted: no"].exists)
        picture("menu-app-disabled")
        XCTAssertTrue(app.buttons["menu.close"].isEnabled)
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
    }

    /// The design's worst case (board Menu-worst), at the usual text size and the largest, to be looked at.
    func testPicturesOfTheWorstCase() {
        for (name, size) in [("usual", "L"), ("largest", "AccessibilityXXXL")] {
            let app = launched(
                "-TrailLogWorst", "YES", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)",
            )
            openByShake(app)

            // Every section has a heading of its own, or comes before the app's rows: the app's name is over none.
            XCTAssertFalse(app.staticTexts["Trail Log"].exists)
            picture("menu-worst-\(name)")
            drag(app, from: 0.85, to: 0.2)
            picture("menu-worst-\(name)-lower")
        }
    }

    func testPicturesOfTheReadyRowsRightToLeftAndAtTheLargestTextSize() {
        let large = launched("-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL")
        openByShake(large)
        XCTAssertTrue(large.staticTexts["Trail Log"].exists)
        picture("ready-rows-largest")
        for page in 1 ... 3 {
            drag(large, from: 0.85, to: 0.25)
            picture("ready-rows-largest-\(page)")
        }

        let app = launched("-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES")
        openByShake(app)
        scroll(app, to: app.sliders["menu.opacity"])
        XCTAssertEqual(app.staticTexts["menu.tilt.value"].label, "12°")
        picture("sliders-right-to-left")
        // The label says what was written, whichever way it is drawn: the picture of the value says how it is drawn.
        XCTAssertTrue(endsInASmallSign(app.staticTexts["menu.tilt.value"]), "12° is drawn as °12")
    }
}

/// How every class of tap tests finds and presses things.
@MainActor
extension XCTestCase {
    func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Drags the menu by its margin, where there is no control to move instead. It is the margin without the scroll
    /// indicator, which is on the left when the app reads right to left: a drag that begins on an indicator that still
    /// shows takes hold of it, and throws the list far the other way.
    func drag(_ app: XCUIApplication, from: Double, to: Double) {
        // shortcut: right to left is known by the two ways the taps launch it, not asked of the app.
        let rightToLeft = ["(he)", "-NSForceRightToLeftWritingDirection"]
        let margin = app.launchArguments.contains(where: rightToLeft.contains) ? 0.98 : 0.02
        // Slowly, and held at the end: the list then moves as far as the finger and no further.
        app.coordinate(withNormalizedOffset: CGVector(dx: margin, dy: from)).press(
            forDuration: 0.05,
            thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: margin, dy: to)),
            withVelocity: .slow,
            thenHoldForDuration: 0.1,
        )
    }

    fileprivate func drag(_ slider: XCUIElement, from: Double, to: Double) {
        slider.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5))
            .press(forDuration: 0.2, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5)))
    }

    /// Down the menu until `element` can be pressed. It never goes up: that would take the sheet with it.
    func scroll(_ app: XCUIApplication, to element: XCUIElement) {
        // It stops there: a `where` on the loop would go on asking all twelve times, right before the press.
        for _ in 1 ... 12 {
            if isClear(element, in: app) {
                break
            }
            drag(app, from: 0.8, to: 0.5)
        }
        XCTAssertTrue(isClear(element, in: app), "\(element) is not on the screen")
    }

    /// A switch is flipped by its knob: a tap on the middle of its row does nothing. A tap the switch didn't take is
    /// made once more, and kept as `lost-tap-<identifier>` with the run's pictures, so that it is seen: lost taps
    /// that turn out to be common are a fault to look for.
    func flip(_ toggle: XCUIElement) {
        let knob = toggle.switches.firstMatch
        let control = knob.exists ? knob : toggle
        let before = toggle.value as? String ?? ""
        let flipped = NSPredicate(format: "value != %@", before)
        func took() -> Bool {
            holds(flipped, of: toggle, within: 4)
        }
        control.tap()
        if took() {
            return
        }
        let note = XCTAttachment(string: "A tap on \(toggle.identifier) left it at \(before): tapped once more.")
        note.name = "lost-tap-\(toggle.identifier)"
        note.lifetime = .keepAlways
        add(note)
        // `mise run taps` counts the attachments, since this line may not come out of its output's filter.
        print("LOST TAP: \(toggle.identifier)")
        control.tap()
        XCTAssertTrue(took(), "\(toggle.identifier) did not flip, tapped twice")
    }
}
