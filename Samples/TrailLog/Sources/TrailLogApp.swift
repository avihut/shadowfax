import SwiftUI

@main
struct TrailLogApp: App {
    @State private var store = TripStore()

    var body: some Scene {
        WindowGroup {
            TripsView()
                // A TRIAL THAT IS NEVER MERGED: a crash on request, some seconds after the start.
                .task {
                    guard UserDefaults.standard.bool(forKey: "TrailLogCrash") else { return }
                    try? await Task.sleep(for: .seconds(4))
                    fatalError("a crash made for the trial")
                }
                .id(TrailScreens.shared.generation)
            #if TRAIL_LOG_MENU
                .trailLogMenu(store) // Before `.environment`: the menu's rows see what is set after it.
            #endif
                .environment(store)
        }
    }
}
