# Parity: the menu

What an app with a menu of its own needs before it can drop it, and what shows that each is there. The tap tests press the sample app's controls in a simulator (`mise run taps`), and are in [`ParityTaps.swift`](../Samples/TrailLog/Taps/ParityTaps.swift) unless another file is named. The other tests run on macOS (`mise run test`).

| What an app needs | How it gets it | What shows it |
| --- | --- | --- |
| Slow animations, on every window, kept across launches | `SlowAnimations()`, from `ShadowfaxDiagnostics` | Tap `testKeptSwitchesLastAcrossALaunchAndOneResetPutsThemBack`: every window's speed, the menu's own too, after a new launch. Test `SlowAnimationsTests` |
| Build and device: version, build, iPhone model, iOS, and a Copy row with the app's own lines | `BuildInfo { [ … ] }` | Tap `testBuildAndDeviceIsCopiedSaysSoAndTheAppsOwnLookReachesTheRows`. Test `BuildInfoTests` |
| "Copied" for a moment after a copy, to VoiceOver too | `BuildInfo`'s Copy row | The same tap, for the words on the row. That VoiceOver says them was not heard: the row posts an announcement |
| The menu opens at launch by an argument | `LaunchArgument()` | Tap `testALowMenuScrollsAndItsGrabberMakesItTaller`, which starts that way. Test `LaunchArgumentTests` |
| The menu closes, and then the app starts its screens over | `menu.close { … }` | Tap `testTheMenuClosesAndThenTheAppStartsItsScreensOver`, from a question and from a sheet. Test `CloseTests`, with no menu up too |
| A shake held off on one screen, but not under what lies over it | `Shake(unless: { … })` | Tap `testAShakeIsHeldOffOnAScreenButNotUnderWhatLiesOverIt`: a sheet, a cover and an alert |
| A switch kept across launches, which a screen follows while it is up | `KeptSwitch` | Taps `testAScreenFollowsAKeptSwitchWhileItIsUp` and `testKeptSwitchesLastAcrossALaunchAndOneResetPutsThemBack`. Test `KeptSwitchTests` |
| One reset of all the menu keeps, with a place for the app's own steps | `ResetEverything { … }`, or `Shadowfax.resetKept()` | Tap `testKeptSwitchesLastAcrossALaunchAndOneResetPutsThemBack`. Test `KeptSwitchTests`, for the order |
| The app's own modifiers around the whole menu | `.around { … }` | Tap `testBuildAndDeviceIsCopiedSaysSoAndTheAppsOwnLookReachesTheRows`: a value of the app's reaches a row |
| Row texts from the app's String Catalog, right to left, the app's identifiers as they are | Nothing to do: the rows are the app's own views | Tap `testTheMenuSpeaksTheAppsLanguageRightToLeft`, in Hebrew |
| Scrolling a low menu scrolls it, and only its grabber makes it taller | `.sheet(heights:)` | Tap `testALowMenuScrollsAndItsGrabberMakesItTaller` |
| A short menu rests low | Nothing to do | Tap `testAShortMenuRestsLowAndALongOneDoesNot`: one row and none, at the usual text size, with pictures at the largest |

What a tester sees of it is in the sample's second menu, "Trail tools": twelve sections, opened by the button with the tools, or by launching Trail Log with `-openDebugMenu YES`.
