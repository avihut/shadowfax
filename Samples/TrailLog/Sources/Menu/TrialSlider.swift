// TRIAL on iOS 18, never merged: a plain Slider in a plain List, to set beside the menu's row.
#if TRAIL_LOG_MENU
    import SwiftUI

    struct TrialSlider: View {
        @State private var share = 0.8

        var body: some View {
            List {
                Slider(value: $share, in: 0 ... 1)
                    .accessibilityIdentifier("trial.slider")
                Text(verbatim: "\(Int((share * 100).rounded()))%")
                    .accessibilityIdentifier("trial.slider.value")
            }
        }
    }
#endif
