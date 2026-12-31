// What the tap tests ask for by a launch argument, to try the menu where Trail Log itself wouldn't take it. An
// app that adds Shadowfax writes none of this.
#if TRAIL_LOG_MENU
    import SwiftUI

    /// `-TrailLogOver sheet|cover|alert` puts that over the trips at launch. `-TrailLogNoShake YES` and
    /// `-TrailLogNoRows YES` leave the shake or the rows out of the menu. `-TrailLogField YES` puts a text field
    /// over the trips, `-TrailLogData YES` gives the app a SwiftData store and the menu a row that uses it, and
    /// `-TrailLogLeft YES` counts what a closed menu leaves in memory. `-TrailLogWakes YES` keeps when the app
    /// wakes while nothing is going on, `-TrailLogNoMenu YES` leaves `.debugMenu` off to show what that is
    /// without the package, and `-TrailLogWakesControl YES` gives the app a timer of its own to be seen.
    /// `-TrailLogSlow YES` adds actions that take a while and a question with a message, `-TrailLogDisabled YES`
    /// turns the app's own views off and redacts them, `-TrailLogPaste YES` adds a row that reads the pasteboard,
    /// and `-TrailLogWorst YES` swaps the rows for the design's worst case. `-TrailLogExportSeconds 5` makes each
    /// trip of an export take that long, and `-TrailLogShare YES` puts buttons over the trips that share a file
    /// from outside the menu.
    struct TapsSetup: ViewModifier {
        static var hasNoShake: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNoShake")
        }

        static var hasNoRows: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNoRows")
        }

        static var hasData: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogData")
        }

        static var countsLeftovers: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogLeft")
        }

        static var countsWakes: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogWakes")
        }

        static var hasNoMenu: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogNoMenu")
        }

        static var hasSlowAction: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogSlow")
        }

        static var isDisabled: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogDisabled")
        }

        static var readsPasteboard: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogPaste")
        }

        static var isWorstCase: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogWorst")
        }

        static var canShare: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogShare")
        }

        static var secondsPerTrip: Double {
            let seconds = UserDefaults.standard.double(forKey: "TrailLogExportSeconds")
            return seconds > 0 ? seconds : 0.4
        }

        static var canTurnDark: Bool {
            UserDefaults.standard.bool(forKey: "TrailLogCanTurnDark")
        }

        private let hasField = UserDefaults.standard.bool(forKey: "TrailLogField")
        private let over = UserDefaults.standard.string(forKey: "TrailLogOver")
        @State private var isSheet = false
        @State private var isCover = false
        @State private var isAlert = false
        @State private var text = ""
        @State private var left = -1
        @State private var wakes = "not counted"

        func body(content: Content) -> some View {
            withStore(content)
                // What an app does to its own views. None of it is meant for the menu.
                .disabled(Self.isDisabled)
                .redacted(reason: Self.isDisabled ? .placeholder : [])
                // The app's own light or dark, which `menu.turnDark` changes while the menu is up.
                .preferredColorScheme(TapsScheme.shared.isDark ? .dark : nil)
                .overlay(alignment: .bottomLeading) { corner }
                .onAppear {
                    // At each launch, so that a version an earlier run left on the pasteboard can't pass for a copy.
                    if Self.readsPasteboard {
                        UIPasteboard.general.string = "not the version"
                    }
                    isSheet = over == "sheet"
                    isCover = over == "cover"
                    isAlert = over == "alert"
                }
                .sheet(isPresented: $isSheet) {
                    under("A sheet") { isSheet = false }
                }
                .fullScreenCover(isPresented: $isCover) {
                    under("A cover") { isCover = false }
                }
                .alert("An alert", isPresented: $isAlert) {
                    Button("OK") {}
                }
        }

        /// The store is set outside `.debugMenu`, as an app sets its own, so the menu's rows reach it.
        @ViewBuilder
        private func withStore(_ content: Content) -> some View {
            if Self.hasData {
                content.modelContainer(for: TapsNote.self, inMemory: true)
            } else {
                content
            }
        }

        @ViewBuilder
        private var corner: some View {
            if hasField {
                TextField("Note", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                    .padding()
                    .accessibilityIdentifier("trips.field")
            }
            if Self.countsLeftovers {
                Button("Left: \(left)") { left = TapsLeftovers.count }
                    .buttonStyle(.glass)
                    .padding()
                    .accessibilityIdentifier("trips.countLeft")
            }
            if Self.countsWakes {
                Button {
                    wakes = "counting" // so an old result is never read for a new one
                    Task { wakes = await TapsWakes.report() }
                } label: {
                    Text(verbatim: "Wakes")
                }
                .accessibilityLabel(Text(verbatim: wakes))
                .buttonStyle(.glass)
                .padding()
                .accessibilityIdentifier("trips.countWakes")
            }
        }

        private func under(_ title: LocalizedStringKey, done: @escaping () -> Void) -> some View {
            NavigationStack {
                Text(title)
                    .toolbar {
                        Button("Done", action: done)
                            .accessibilityIdentifier("over.done")
                    }
            }
        }
    }

    /// Keeps when the main run loop wakes over twenty seconds, and says the longest stretch without a wake. It waits
    /// ten seconds first, for what iOS does after a launch to be over.
    @MainActor
    enum TapsWakes {
        static func report() async -> String {
            try? await Task.sleep(for: .seconds(10))
            // One wake a second, to show that such a timer cuts every stretch to its own length.
            let control = UserDefaults.standard.bool(forKey: "TrailLogWakesControl")
                ? Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in }
                : nil
            let start = ProcessInfo.processInfo.systemUptime
            var times: [TimeInterval] = []
            let observer = CFRunLoopObserverCreateWithHandler(
                nil, CFRunLoopActivity.afterWaiting.rawValue, true, 0,
            ) { _, _ in times.append(ProcessInfo.processInfo.systemUptime - start) }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
            try? await Task.sleep(for: .seconds(20))
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            control?.invalidate()

            // The start and the end of the twenty seconds are edges of a stretch too.
            let edges = [0] + times + [ProcessInfo.processInfo.systemUptime - start]
            let longest = zip(edges, edges.dropFirst()).map { $1 - $0 }.max() ?? 0
            let list = times.map { $0.formatted(.number.precision(.fractionLength(1))) }.joined(separator: " ")
            return "gap \(Int((longest * 10).rounded())) tenths, \(times.count) wakes at \(list)"
        }
    }

    /// What the app has chosen for itself, as an app's own settings would hold it.
    @Observable
    @MainActor
    final class TapsScheme {
        static let shared = TapsScheme()
        var isDark = false
    }
#endif
