# The design

Shadowfax was designed before it was built, and this folder is what the build follows.

| What | Where |
| --- | --- |
| The spec: ground rules, architecture, triggers, extensions, diagnostics, reporting, security | [`spec.md`](spec.md). Where it is silent or looks wrong, ask the lead: never guess at a rule |
| The screens | [`screens/`](screens/): one plain page per board, 390 points wide. [`screens/index.json`](screens/index.json) lists each board's name, what it shows and its height |
| The mark | [`../logo.svg`](../logo.svg) |

## The ground rules, in short

The spec has each rule's full text. Rules 1 to 10 are the owner's, and 11 to 20 make them hold.

1. No architecture is forced on the app.
2. An app can keep the package and its code out of App Store builds, safely. This is the most important rule.
3. Three tenets: full developer extensibility, integrated diagnostics, and reports of issues and feedback from test users.
4. The app chooses how the menu opens: a shake, a button, or something that happens in the app, such as a crash, an exception or an odd state found at run time.
5. Ready-made diagnostics are used as needed, or left out completely.
6. A report bundles everything: screenshots, state, logs. It reaches a developer.
7. Where a report goes can be anything: an email, an API, a third-party system.
8. Secure and safe, as far as the platform allows. A developer is never forced to leak what the platform itself wouldn't have forced them to leak.
9. Feedback in the store app is the app's own matter.
10. iPhone first. An Android counterpart follows.
11. Everything is an extension.
12. Linked but not started, it does nothing.
13. Its absence can be checked.
14. A second lock: it refuses to start in a customer's install unless the app says otherwise.
15. Nothing runs while the menu is closed.
16. Nothing leaves the device unseen.
17. No secret has to be compiled into the app.
18. An app carries only what it uses.
19. It looks and reads like the app.
20. It is simple to adopt: one package, one file, one line.

## How to look at a screen

Open `screens/<Name>.html` in a browser. Each page is one iPhone screen, 390 by 844 points unless `index.json` gives another height. A screen that is taller than a phone shows something as the reporter scrolls it.

- The boards fall in three rows: the menu (row 0 in `index.json`), reporting an issue (row 1344), and the three questions the package asks (row 3054).
- **A board fixes the structure, the order, the words and the states.** It does not fix a pixel. Build with the system's own controls first: lists, sheets with their heights, buttons, pickers. Where the system's control and the board differ in a detail, the system wins.
- **The words on a board are the package's default strings.** Each can be replaced by the app.
- The sample app in the boards is Trail Log, tinted `#0B6E63`. The tint is always the app's own.
- Every row of boards has its empty cases and its worst case. Build them too: an empty menu, a report with nothing in it, a report too large for where it goes.
- Three things have no board here and still have to hold: the menu in the dark, the menu right to left, and a low sheet with the app live behind it. The plan's tasks V1.2 and V1.5 name them.

## What the boards don't show

Motion, haptics, VoiceOver's reading order and iPad are not drawn. Take the system's behaviour, give every control a label and an identifier, mark what you chose with `// shortcut:` when it is one, and say so in your report.
