# The second lock

Your app keeps Shadowfax out of its store build ([keeping it out](keeping-it-out.md)). Should it get there all the same, the second lock holds: in a customer's install the package stays shut. A customer's install is one from the App Store, another marketplace or the web. There is nothing to set up.

**No answer counts as a customer's.** Where the app itself can't tell, the package asks the system, and until an answer is there nothing of the menu starts: no shake, and `open()` shows nothing. An `open()` in that time runs once the answer is yes. A call that fails or never comes back leaves the package shut. It asks again at each `open()` and when the app comes to the front. The answer is never kept for a later launch, since the build a tester had can be the very one that goes to the store. Apple's log says why it is shut (subsystem `Shadowfax`), in one line a launch for each reason: a customer's install, the system couldn't say, or the system hasn't answered yet. When the yes comes after such a line, one more says `Open: the system has answered.`, so the last line is the true state.

To open it for customers too, say so: `Shadowfax(startsForCustomers: true) { … }`. You then take it on that anyone who has the app can open the menu and use what is in it.

## How an install is told

In this order. The first that answers, answers.

1. **The simulator.** Known when the app is compiled. No store build runs there.
2. **The provisioning profile in the app,** `embedded.mobileprovision`: it counts when it lists devices (`ProvisionedDevices`) or is for all of an organisation's (`ProvisionsAllDevices`). The package looks for those two names and keeps and logs nothing of the file, which holds device ids and your team.
3. **The system:** MarketplaceKit's `AppDistributor.current`. `appStore`, `marketplace` and `web` stay shut, as does a kind Apple adds later. `testFlight` and `other` (enterprise and education) start.

## What is proven, and what is not

Proven by a test here means that the package does the right thing **when it is told so**. Of the installs on an iPhone, only a debug build from Xcode by cable was tried. No TestFlight or App Store install was.

| Install | What should answer | The package | Tried on such an install | What would prove it |
| --- | --- | --- | --- | --- |
| Simulator | Step 1 | Starts | Yes: the tap tests shake Trail Log open in it, on every change | |
| From Xcode by cable, debug or release | Step 2: the profile lists devices | Starts | A debug build: yes, Trail Log on an iPhone with iOS 27.3 opened on a shake. Which step answered wasn't looked at. A release build: **no** | Install a release build of Trail Log on an iPhone and shake it |
| Ad hoc, also through another service that installs ad hoc builds | Step 2: the profile lists devices | Starts | **No** | The same with an ad hoc build |
| Enterprise | Step 2: the profile is for all devices | Starts | **No** | The same with an enterprise build |
| TestFlight | Step 3: `testFlight` | Starts | **No** | Shake a TestFlight build: online, offline, and right after the install |
| App Store | Step 3: `appStore` | Stays shut | **No** | An App Store build of an app that links the package: the menu must not open |
| Another marketplace | Step 3: `marketplace` | Stays shut | **No** | An install from one, in a region that has them |
| The web | Step 3: `web` | Stays shut | **No** | An install from a developer's website, where Apple allows it |

Also not known: how long `AppDistributor.current` takes, whether it needs the network, and what it says on an install from Xcode or ad hoc. Apple's pages say none of this. A forum thread on Apple's site is titled "Unable to determine the installation source via MarketplaceKit AppDistributor.current" (thread 750564, only its title was read). If the call misbehaves in TestFlight, testers there get no menu.

## What each fact rests on

Apple's pages as they stood on 31 December 2026.

- [TN3125, Inside Code Signing: Provisioning Profiles](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles): an app downloaded from the App Store contains no embedded profile; an App Store profile has no `ProvisionedDevices`; an in-house (enterprise) one has `ProvisionsAllDevices`; iOS looks for the profile at `embedded.mobileprovision`. The same note says these are details that aren't API and may change. So the package takes a profile only as a reason to start, never the lack of one.
- [`AppDistributor`](https://developer.apple.com/documentation/marketplacekit/appdistributor): the values and which installs they stand for. [`current`](https://developer.apple.com/documentation/marketplacekit/appdistributor/current) is `async throws`. Neither page speaks of the network, of signing in, of time, or of development, ad hoc or simulator installs. iOS 17.4 and later.

## What else could tell, and why it isn't used

| Way | Network | Can ask to sign in | What Apple says of it | Why not |
| --- | --- | --- | --- | --- |
| [`AppTransaction.shared`](https://developer.apple.com/documentation/storekit/apptransaction/shared), its `environment` | "may require network connectivity" | It throws when the person isn't signed in; [`refresh()`](https://developer.apple.com/documentation/storekit/apptransaction/refresh()) puts up a sign-in prompt | The [values](https://developer.apple.com/documentation/storekit/appstore/environment) are `production`, `sandbox` and `xcode`, a server's environment. Which install gets which is not said | It answers about purchases, not about how the app was installed |
| The receipt's file name (`sandboxReceipt`) | No | No | [`appStoreReceiptURL`](https://developer.apple.com/documentation/foundation/bundle/appstorereceipturl) is deprecated since iOS 18. No page says what the name means | Deprecated, its meaning undocumented, and one developer reports `sandboxReceipt` on installs from Xcode and ad hoc too |
| The profile alone | No | No | See TN3125 above | It can't tell TestFlight from the App Store |

None of what the lock uses is on Apple's [required-reason list](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api): `mise run reasons` reads the built package for iOS and fails on anything that is.
