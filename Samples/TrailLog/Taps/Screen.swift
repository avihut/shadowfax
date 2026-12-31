import XCTest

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

    /// The same question again at full height, to compare with, and then what the app saw under both.
    func noteUnderAQuestionAtFullHeight(_ app: XCUIApplication) {
        let ask = app.buttons["tools.startOver"], confirm = app.buttons["tools.startOver.confirm"].firstMatch
        scroll(app, to: ask, from: 0.8, to: 0.5)
        ask.tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        pause()
        let atFull = app.buttons["trips.row.1"].exists
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap() // beside it: the question goes
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        app.buttons["menu.close"].tap()
        XCTAssertTrue(app.buttons["menu.close"].waitForNonExistence(timeout: 10))
        let under = app.buttons["trips.under"]
        under.tap()
        note("under-a-question-why", "at full height the test sees the trip: \(atFull)\n\(under.label)")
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

    /// Every window's speed is a fifth.
    func isSlowed(_ speeds: XCUIElement) -> Bool {
        reads(speeds, "0.2")
    }

    /// Every window's speed is the system's.
    func isAsUsual(_ speeds: XCUIElement) -> Bool {
        reads(speeds, "1")
    }

    private func reads(_ speeds: XCUIElement, _ speed: String) -> Bool {
        let read = speeds.label.split(separator: " ").dropFirst()
        return !read.isEmpty && read.allSatisfy { $0 == speed }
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
