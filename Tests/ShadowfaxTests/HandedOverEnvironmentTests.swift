#if canImport(AppKit)
    import AppKit
    @testable import Shadowfax
    import SwiftUI
    import Testing

    /// An open menu follows the app only if the environment is handed over again on every change, though nothing
    /// reads a key of it on the way.
    @MainActor
    struct HandedOverEnvironmentTests {
        @Test
        func `every change is handed over`() {
            _ = NSApplication.shared
            let store = Store()
            var handed = EnvironmentValues()
            let host = NSHostingView(rootView: Root(store: store) { handed = $0 })
            let window = NSWindow(contentRect: .zero, styleMask: [], backing: .buffered, defer: false)
            window.contentView = host
            func settle() {
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            }

            settle()
            // Twice: a view that is run again once, for any reason, would pass the first change.
            for count in [3, 0] {
                store.count = count
                settle()
            }

            // Read only now: reading a key earlier would itself get the view run again.
            #expect(handed.handedCount == 0)
        }
    }

    @Observable
    @MainActor
    private final class Store {
        var count = 5
    }

    private extension EnvironmentValues {
        @Entry var handedCount = -1
    }

    private struct Root: View {
        let store: Store
        let take: (EnvironmentValues) -> Void

        var body: some View {
            Color.clear
                .background { Anchor().handingOverEnvironment(to: take) }
                .environment(\.handedCount, store.count)
        }
    }

    /// As the menu's anchor is: a representable, which takes what is around it.
    private struct Anchor: NSViewRepresentable {
        func makeNSView(context _: Context) -> NSView {
            NSView()
        }

        func updateNSView(_: NSView, context _: Context) {}
    }
#endif
