import SwiftUI

@main
struct TrailLogApp: App {
    @State private var store = TripStore()

    init() {
        TrailLogbook.launched(trips: Trip.samples.count)
    }

    var body: some Scene {
        WindowGroup {
            TripsView()
                .id(TrailScreens.shared.generation)
            #if TRAIL_LOG_MENU
                .trailLogMenu(store) // Before `.environment`: the menu's rows see what is set after it.
            #endif
                .environment(store)
        }
    }
}
