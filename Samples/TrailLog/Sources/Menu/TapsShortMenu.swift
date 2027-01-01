// For the tap tests of the short menu: a menu of as many rows as a test asks for, and how high its sheet came.
#if TRAIL_LOG_MENU
    import notify
    import Shadowfax
    import SwiftUI

    /// `-TrailLogRows 3` swaps Trail Log's rows for that many, two at the least. `-TrailLogNamesLarge YES` names the
    /// full height for the Debug menu, and `-TrailLogNamesLow YES` a low one under it.
    extension TapsSetup {
        static var rowCount: Int? {
            let count = UserDefaults.standard.integer(forKey: "TrailLogRows")
            return count > 1 ? count : nil
        }

        static var heights: [Shadowfax.SheetHeight] {
            if UserDefaults.standard.bool(forKey: "TrailLogNamesLow") {
                return [.points(320), .large]
            }
            return UserDefaults.standard.bool(forKey: "TrailLogNamesLarge") ? [.large] : []
        }
    }

    /// The first row says how often it appeared and how often its task ran, the next takes text, the one after
    /// pushes a screen where there is room for it, and the last brings three rows more.
    struct TapsShortRows: View {
        let count: Int
        private let counts = TapsShortCounts.shared
        @State private var text = ""

        var body: some View {
            Text(verbatim: "appeared \(counts.appeared), ran \(counts.ran)")
                .onAppear { counts.appeared += 1 }
                .task { counts.ran += 1 }
                .accessibilityIdentifier("menu.counted")
            ForEach(0 ..< count - 2 + counts.added, id: \.self) { index in
                switch index {
                case 0:
                    TextField(text: $text) { Text(verbatim: "Row 1") }
                        .accessibilityIdentifier("menu.shortField")
                case 1:
                    NavigationLink {
                        Text(verbatim: "A screen of the app’s own")
                            .accessibilityIdentifier("menu.shortPushed")
                            .navigationTitle(Text(verbatim: "Pushed"))
                    } label: {
                        Text(verbatim: "Row 2")
                    }
                    .accessibilityIdentifier("menu.shortLink")
                default:
                    Text(verbatim: "Row \(index + 1)")
                }
            }
            Button { counts.added = 3 } label: { Text(verbatim: "Add rows") }
                .accessibilityIdentifier("menu.addRows")
        }
    }

    @Observable
    @MainActor
    final class TapsShortCounts {
        static let shared = TapsShortCounts()
        var appeared = 0
        var ran = 0
        var added = 0
    }

    /// Reads the top edge of the menu's sheet at every frame, from the moment its window is on the screen, as it is
    /// drawn. A test asks by a notification and reads a file. Only where the test names the file.
    @MainActor
    final class TapsSheetTop: NSObject {
        private static let shared = TapsSheetTop()
        private weak var menu: UIWindow?
        private var link: CADisplayLink?
        private var tops: [CGFloat] = []
        // TRIAL on iOS 26.0: when the reading began, in seconds of the media clock, since the reading began late there.
        private var shownAt = 0.0
        private var tickedAt: Double?
        private var drawnAt: Double?
        private var ticksWithout = 0

        static func listen() {
            guard let path = ProcessInfo.processInfo.environment["TRAIL_LOG_SHEET"] else { return }
            NotificationCenter.default.addObserver(
                shared, selector: #selector(appeared), name: UIWindow.didBecomeVisibleNotification, object: nil,
            )
            var token: Int32 = 0
            notify_register_dispatch("TrailLog.saySheet", &token, .main) { _ in
                MainActor.assumeIsolated { shared.write(to: path) }
            }
        }

        @objc private func appeared(_ notification: Notification) {
            guard let window = notification.object as? UIWindow, "\(type(of: window))" == "MenuWindow" else { return }
            menu = window
            tops = []
            shownAt = CACurrentMediaTime()
            tickedAt = nil
            drawnAt = nil
            ticksWithout = 0
            link?.invalidate()
            link = CADisplayLink(target: self, selector: #selector(read))
            link?.add(to: .main, forMode: .common)
        }

        @objc private func read() {
            // Ten seconds of frames at the most, or until the menu is gone.
            guard tops.count < 600, let menu, !menu.isHidden else {
                link?.invalidate()
                return
            }
            let now = CACurrentMediaTime()
            tickedAt = tickedAt ?? now
            guard let sheet = menu.rootViewController?.presentedViewController?.view.layer.presentation(),
                  let window = menu.layer.presentation()
            else {
                if tops.isEmpty {
                    ticksWithout += 1
                }
                return
            }
            drawnAt = drawnAt ?? now
            tops.append(sheet.convert(CGPoint.zero, to: window).y)
        }

        /// The first top read, the highest, the last, how many were read, and the screen's height, all in points.
        private func write(to path: String) {
            let read = [tops.first, tops.min(), tops.last].map { Int($0 ?? -1) }
            let answer = (read + [tops.count, Int(menu?.bounds.height ?? -1)]).map(String.init).joined(separator: " ")
            // TRIAL: written first, so that it is there when the test has the answer.
            let after = { (time: Double?) in time.map { "\(Int(($0 - self.shownAt) * 1000)) ms" } ?? "never" }
            let times = "after the menu's window was visible: first tick \(after(tickedAt)), first frame with a layer "
                + "\(after(drawnAt)), ticks with no layer before it \(ticksWithout)"
            try? times.write(toFile: path + "-times", atomically: true, encoding: .utf8)
            try? answer.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }
#endif
