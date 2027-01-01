// A TRIAL THAT IS NEVER MERGED: the app's picture taken several ways at one moment, each written out and said in
// words. It runs only where a tap test names a folder for it.
#if canImport(UIKit)
    import UIKit

    @MainActor
    enum TrialWays {
        private static var taken = 0

        // swiftlint:disable:next function_body_length
        static func run(_ scene: UIWindowScene, _ windows: [UIWindow]) {
            guard let folder = ProcessInfo.processInfo.environment["TRIAL_WAYS_DIR"] else { return }
            taken += 1
            let bounds = scene.screen.bounds

            func renderer(opaque: Bool) -> UIGraphicsImageRenderer {
                let format = UIGraphicsImageRendererFormat(for: windows[0].traitCollection)
                format.opaque = opaque
                format.preferredRange = .standard
                return UIGraphicsImageRenderer(bounds: bounds, format: format)
            }

            func said(_ way: String, _ image: UIImage, since start: Date, answers: [Bool]) -> String {
                let took = Int((Date().timeIntervalSince(start) * 1000).rounded())
                let url = URL(filePath: folder).appending(path: "ways-\(taken)-\(way).png")
                try? image.pngData()?.write(to: url)
                return "\(way): \(took) ms, drawHierarchy \(answers); \(looked(image))"
            }

            // Every window drawn into one context, the first way and the lead's (a) and (c).
            func together(_ way: String, opaque: Bool, afterUpdates: Bool) -> String {
                let start = Date()
                var answers: [Bool] = []
                let image = renderer(opaque: opaque).image { _ in
                    for window in windows {
                        answers.append(window.drawHierarchy(in: window.frame, afterScreenUpdates: afterUpdates))
                    }
                }
                return said(way, image, since: start, answers: answers)
            }

            // The lead's (b): each window into a picture of its own with transparency, laid over into an opaque one.
            func apart(_ way: String) -> String {
                let start = Date()
                var answers: [Bool] = []
                let each = windows.map { window in
                    renderer(opaque: false).image { _ in
                        answers.append(window.drawHierarchy(in: window.frame, afterScreenUpdates: false))
                    }
                }
                let image = renderer(opaque: true).image { _ in
                    each.forEach { $0.draw(in: bounds) }
                }
                let line = said(way, image, since: start, answers: answers)
                let alone = each.enumerated().map { "  window \($0.offset) alone: \(looked($0.element))" }
                return ([line] + alone).joined(separator: "\n")
            }

            func described(_ window: UIWindow) -> String {
                "\(String(reflecting: type(of: window))) level \(window.windowLevel.rawValue) "
                    + "isOpaque \(window.isOpaque) hidden \(window.isHidden) key \(window.isKeyWindow) "
                    + "frame \(window.frame) alpha \(window.alpha)"
            }

            var lines = ["taking \(taken). Drawn, in this order:"]
            lines += windows.enumerated().map { "  \($0.offset): \(described($0.element))" }
            lines.append("All of the scene's:")
            lines += scene.windows.map { "  \(described($0))" }
            lines.append(together("as-is", opaque: true, afterUpdates: false))
            lines.append(together("a-not-opaque", opaque: false, afterUpdates: false))
            lines.append(apart("b-each-apart"))
            lines.append(together("c-after-updates", opaque: true, afterUpdates: true))
            let text = lines.joined(separator: "\n")
            try? text.write(toFile: "\(folder)/ways-\(taken).txt", atomically: true, encoding: .utf8)
        }

        /// The middle and four corners, as red, green, blue and alpha, and whether all five are black.
        private static func looked(_ image: UIImage) -> String {
            guard let whole = image.cgImage else { return "no image" }
            let width = whole.width, height = whole.height
            let places = [
                (width / 2, height / 2), (4, 4), (width - 5, 4), (4, height - 5), (width - 5, height - 5),
            ]
            let pixels = places.map { place -> [UInt8] in
                var pixel = [UInt8](repeating: 0, count: 4)
                guard let one = whole.cropping(to: CGRect(x: place.0, y: place.1, width: 1, height: 1)) else {
                    return pixel
                }
                pixel.withUnsafeMutableBytes { bytes in
                    CGContext(
                        data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
                    )?.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                }
                return pixel
            }
            let isBlack = pixels.allSatisfy { $0[0] < 3 && $0[1] < 3 && $0[2] < 3 && $0[3] == 255 }
            let isClear = pixels.allSatisfy { $0[3] == 0 }
            let words = isBlack ? "ALL BLACK" : isClear ? "ALL CLEAR" : "not all black"
            return "\(words), middle and corners \(pixels)"
        }
    }
#endif
