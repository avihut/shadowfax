<p align="center"><img src="docs/logo.svg" width="128" height="128" alt="Shadowfax: a silver horse at full gallop"></p>

# Shadowfax

A debug menu and issue reporter for iPhone apps, as a Swift package for test builds.

- **The app decides everything.** How the menu opens, what is in it, and where a report goes. Every part is an extension, the ready-made ones included.
- **A store build holds none of it.** The package ships with a check that reads a built app and says so: [keeping it out](docs/keeping-it-out.md).
- **A tester sees what they send.** A report is put together on the phone, shown whole, and leaves only on their tap.

Nothing is built yet. [`docs/plan.md`](docs/plan.md) says what comes in which order, and [`docs/design/README.md`](docs/design/README.md) holds the design.

MIT licence. See [`LICENSE`](LICENSE).
