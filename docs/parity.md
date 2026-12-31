# Parity

What an app with a debug menu of its own had, and what shows that the package does it too. A test is in `Tests/`, on macOS. A tap is a test of `Samples/TrailLog/Taps/` that presses the sample app's controls in a simulator.

## Long actions (V1.8)

| What | Shown by |
| --- | --- |
| Asks first, with words that are true then | tap `testAnActionEndsDoneOrFailedAndAsksWhatIsTrueThen` |
| A question with a message, and one put away that runs nothing | tap `testAnActionGoesOnWhileTheMenuIsClosedAndTheScreenIsHeldOn` |
| Shows its progress | tap `testALongActionShowsItsProgressIsStoppedAndEndsInAFile`; test `an action is running with the progress it says, then done` |
| Can be stopped | the same tap; test `pressing Stop cancels the task, and nothing is asked or said of an error after it` |
| Goes on when the menu is closed, or the row is scrolled away, and the row shows it again | tap `testAnActionGoesOnWhileTheMenuIsClosedAndTheScreenIsHeldOn` |
| A second start while it runs does nothing | test `a second start while a run is going does nothing` |
| Nothing of the package's is left once it has ended | test `when an action has ended, nothing of it is held` |
| The screen doesn't lock while it runs, and the setting is then as before, or off if the app turned it off meanwhile | tests `the screen is held on from start to ending, and is then as before` (done, failed, stopped, finished after Stop), `a setting the app turns off during a run stays off`, `with two at once, it is held until the last one ends`, `a plain action leaves the setting alone`; the same tap reads the setting |
| Done | tap `testAnActionEndsDoneOrFailedAndAsksWhatIsTrueThen` |
| Done, with a list of what is missing | tap `testALongActionShowsItsProgressIsStoppedAndEndsInAFile`, the export of the tracks |
| Failed, with the reason and "Try again" | tap `testAnActionEndsDoneOrFailedAndAsksWhatIsTrueThen` |
| For each error the app decides the words and what follows, the menu closing and the screens rebuilt | tap `testAnErrorOfTheAppsChoosingClosesTheMenuAndTheScreensAreRebuilt`; test `an error that closes the menu waits for it, is said, and then what follows runs` |
| An ending is said when the menu is gone: every one of a long action, only a failure of a plain one | tap `testAnEndingIsSaidOverTheAppWhenTheMenuIsGone`; test `with the menu gone, a long action says every ending and a plain one only a failure` |
| An ending seen in the menu is gone at the next opening | the same tap; test `an ending the row showed is gone at the next opening, and one it didn't stays` |
| The app ended in the middle: the row says so at the next opening, once | tap `testAnAppEndedInTheMiddleIsSaidAtTheNextOpening`; tests `a run the app was ended in the middle of says so, once`, `what was left is read before another run is written` |
| Ends in a file for the share sheet, over the menu and with the menu gone | taps `testALongActionShowsItsProgressIsStoppedAndEndsInAFile`, `testAnEndingIsSaidOverTheAppWhenTheMenuIsGone` |
| The share sheet from outside the menu, and asked for while the app isn't in front | tap `testAFileIsSharedFromOutsideTheMenu` |
| The app is told when there is nothing to show the sheet from | tap `testAFileIsSharedFromOutsideTheMenu` (a file that isn't there); test `with nothing to show it from, it says so and removes nothing`. No test takes every scene from the app: that is by reading only |
| A file is removed only when the app says so: once its sheet closes | tap `testAFileIsSharedFromOutsideTheMenu`; tests `once the sheet closes, the file is removed only when the app says so`, `a shared file is removed only when the app says so` |
| The same for a file finished after Stop, and never a folder | tests `a file finished after Stop is removed only when the app says so`, `a folder is never removed` |
