# Moving from your own debug menu

Your rows are SwiftUI views, so most of them move as they are. This page says what replaces the rest, and an order in which your app works after every step. Start with the [quick start](../README.md#quick-start).

## What replaces what

| In your menu | With Shadowfax |
| --- | --- |
| Your own shake handling | `Shake()` |
| A shake that stays quiet on one screen | `Shake(unless: { TripMap.isOnScreen })`. Not for a screen that is itself a sheet or a cover |
| A button, a settings row or a long press that opens the menu | The same control, calling `TestTools.menu.open()` |
| A launch argument that opens it, for UI tests | `LaunchArgument()`, and launch with `-openDebugMenu YES` |
| The menu's list, its sections and screens | Your sections and `NavigationLink`s inside `Rows { … }` |
| A toggle, a picker, a stepper, a text field | The same SwiftUI view |
| The sheet's detents, and an app that stays live behind it | `.sheet(heights: [.medium, .large], liveBehindLowest: true)` |
| The menu's title | `Shadowfax(title: "Tools") { … }` |
| Fonts, styles and environment values for the whole menu | `.around { $0.fontDesign(.rounded) }`. Your tint is used already |
| A button that shows running, done or failed | `ActionRow` |
| A question before an action | `ActionRow`'s `ask:` |
| A long job with a progress bar, Stop and a file to share | `ActionRow` whose action is handed `progress` and returns `.done(file:)`. The screen does not lock meanwhile |
| Your own words for an error, or an error that closes the menu | `ActionRow`'s `onError:`, which returns an `ActionFailure` |
| Closing the menu, then rebuilding your screens | `TestTools.menu.close { appState.startOver() }` |
| A share sheet from outside the menu | `TestTools.menu.share(file)` |
| A slider that shows its value | `SliderRow` |
| A value that a long press copies | `.copies(_:)` on the row |
| A switch kept across launches | `KeptSwitch("map.grid")`. It keeps a yes or no, nothing else |
| "Reset everything" | `ResetEverything { … }`, with your own steps inside |
| Version, build and device, with a copy button | `BuildInfo { ["Branch: main"] }`, from `ShadowfaxDiagnostics` |
| Slow animations | `SlowAnimations()`, from `ShadowfaxDiagnostics` |
| Translated rows, right to left, identifiers for UI tests | Nothing to do: the rows are your own views |

There is nothing ready-made for a kept choice or number (keep it where you keep it now), a log viewer, or running one action from a launch argument or a link.

For `ShadowfaxDiagnostics`, [add its product](keeping-it-out.md#2-one-target-linked-per-configuration) and `import ShadowfaxDiagnostics`.

## The order

1. **Add the package beside your menu.** Follow the quick start, but list no `Shake()` yet. Then give your old menu one more button:

   ```swift
   #if TEST_TOOLS
   Button("New menu") { TestTools.menu.open() }
   #endif
   ```

2. **Move one section at a time** into `Rows { … }`, and take it out of the old menu. A row that closed your menu now calls `TestTools.menu.close()`.
3. **Swap in the ready rows** where you like, one at a time.
4. **Move the ways in** when the old menu is empty: list `Shake()`, point your own buttons at `TestTools.menu.open()`, and take your shake handling out. Change your UI tests' launch argument if they had one.
5. **Delete the old menu** and the "New menu" button. Archive your store build and [check it](keeping-it-out.md#the-check).

## Behind your flag

Your store build does not have the package, so every line that names something of it sits behind your flag. That includes a screen of your app that reads a `KeptSwitch`. It is often simpler to hand such a screen a plain value of your own where you attach the menu, as [Trail Log](../Samples/TrailLog/Sources/Menu/TrailLogMenu.swift) does with `showsTripMarkers`.

## What behaves differently

**Rows**

- A row sees the environment that is set **outside** `.debugMenu`. So write `.debugMenu` first, then `.environment(…)`.
- A `KeptSwitch` starts off. What your old switch had stored is not read.
- A destructive row needs a `Section` of its own to stand clear of the one above.
- The app's name heads the loose rows of each `Rows`. Use one `Rows`, or give your sections headings.

**Actions**

- Closing the menu does not cancel an `ActionRow`'s action. Only Stop does.
- With the menu closed, a long action says over the app how it ended, and a short one only says a failure. An ending that came while its row was scrolled away or under a pushed screen is said the same way when the menu closes.
- An action that ends in `menu.close { … }` leaves no check mark, if the action calls it itself, not from a callback or a `Task.detached`.
- Share on a file that is gone says so.

**The menu**

- With no heights given it opens at full height, even with one row.
- The keyboard does not come back after it closes.
- A shake while a text field is in use also brings up the system's "Undo Typing" question.
- With several windows, as on an iPad, it opens in the one that was attached or updated last, not the one in front.
