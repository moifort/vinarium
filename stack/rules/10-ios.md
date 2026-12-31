# iOS

SwiftUI, Swift 6 strict concurrency, Apollo iOS for typed operations generated into
`Generated/GraphQL/` (never edited), Firebase Auth with Sign in with Apple, Sentry. Xcode file
system synchronised groups: a new file is picked up without touching the project. Long form in the
`ios-feature` skill.

## The one rule

**A view is either pure or connected, and its name says which.**

- **Pure**: receives values and actions, draws them. No API call, no fetching `.task`, no
  `.shared` singleton, no notification centre. Renders in a `#Preview` from fixtures alone.
  Everything under `components/` and `Shared/Components/` is pure, and
  `bun run ios:components` fails the build when it is not.
- **Connected**: the `{Feature}Screen` at the root of a feature. It owns the ViewModel, the
  tasks, the change notices, the navigation and the sheets, and hands values and actions to its
  `Page`. It draws nothing of its own.

## Layout

```
Shared/Components/{atoms,molecules,organisms,styles}/   design system, pure
Shared/Platform/            UIKit wrappers: camera, mail composer, web view
Shared/Shell/               the app around the tabs: launch curtain, update-required screen
Features/{Domain}/
  {Feature}Screen.swift     connected
  {Feature}ViewModel.swift  state and actions, init(client:)
  {Domain}Client.swift      struct of async closures, .live and .preview
  {Domain}API.swift         GraphQL operations to app models, the only file that sees Apollo types
  {Domain}Models.swift      Sendable app models
  {Domain}Fixtures.swift    preview and test data
  components/{organisms,pages}/
```

- Domains follow the business, not the tabs. A component another domain needs is imported, not
  copied.
- Atoms and molecules live only in `Shared/`; a domain holds organisms and pages. A component
  small enough to be an atom carries no business meaning.
- Naming carries the category: `Screen` connected, `Page` pure whole screen, `Section`, `Card`,
  `Strip`, `Row`, `Tile` for organisms and molecules. A file named `…View` says nothing; new
  files never use it, except the UIKit wrappers named after what they wrap.
- One component per file, named after it. A private helper only that file uses may stay.

## Screen, page, action

- **One `onAction` per page, over an `enum`.** The screen's `switch` is exhaustive: an action
  added to the page and forgotten in the screen does not compile. A page with a dozen optional
  closures compiles with one left unwired. An organism with one or two actions takes plain
  closures.
- An action whose next step waits on the server is `async`, awaited through `AsyncButton` /
  `AsyncToolbarButton`, which draw the shared working state (see "Buttons" below). An action
  that needs no answer, and a page action that only opens or switches, takes a plain closure.
- Navigation state (which sheet, which destination) lives in the screen; the page only says what
  was tapped.
- Leaves take primitives (`String`, `Int?`, `Date?`, `Bool`, a logic-free enum, closures), never a
  domain struct; an organism may take a domain model and is the mapping boundary. Beyond about
  five parameters, a nested `Item` struct.

## ViewModel and client

- The client is a **struct of `@Sendable` closures** with `.live` and `.preview`, not a protocol:
  a test builds the client it needs inline, overriding one closure.
- The ViewModel is `@MainActor @Observable`, state `private(set)`, errors through the shared
  `reportError()`, never a generated type in sight.
- Business logic leaves the views: "look it up, then add it" exists once, as a client call or a
  domain function; formatting a line is a pure function on the model.
- No singleton read in a component: app services are read by the screen and passed down, or
  injected through the environment.
- **A loop that waits asks whether its task was cancelled.** Once the view is gone,
  `try? await Task.sleep` returns at once and the loop holds the main thread: test
  `Task.isCancelled` in its condition, or let `try await` throw. `bun run ios:components` refuses the
  loop that does neither; `// never cancelled: <why>` above it accepts one nothing can cancel.
- **What the person did during a wait stays.** A page that reloads after a slow call merges the answer
  into the current state: a heart given meanwhile is still there. A test toggles it during the wait.

## Loading and failures

Every network call shows that it runs, except a refresh over content already on screen. A list
with nothing yet shows a `ProgressView` in its body, never full screen over the chrome. A button
that triggers a mutation follows "Buttons" below: it acts at once, or it shows the shared
working state when its next step waits on the answer.

**A tap navigates at once.** Tapping a cover, a row or a link pushes the page in the same frame,
with what the list already knows (cover, title) and a loader for the rest. The page loads
itself; nothing is awaited before the push. A tap that seems to do nothing while a request
runs is a bug, wherever it happens.

- Over content already on screen, a failure says nothing: the rows stay. Replacing a good list
  with an empty one reads as data loss. The error still goes to Sentry.
- Over an empty screen, `EmptyState.failure(title, message, retry)`.
- Every screen that loads is pullable: refresh is the retry.
- A cancellation is not a failure: check it and return.

## Snapshots

**Only for a screen that changes slowly and that the person recognises** (a library, a list of
series): it keeps what it showed last on disk and reopens on it. Never for a screen whose state
must be exact at opening (a quota, a subscription, an inventory count, a cart): a stale snapshot
there misleads. When it applies: read synchronously in the ViewModel's `init`, written after each
successful load off the main actor, one file per view and filter, **never more than the first
page**, versioned (bump when the type changes shape; an older file is ignored), cleared at
sign-out and account deletion. The refresh that follows animates rows into place. Images are
cached by what they are, not by their signed URL. No normalised client cache beyond this.

**The first frame reads and decodes no picture from disk.** That synchronous read is for a small file of
rows. A blurred background or a wall of covers shows at once what memory holds, else its placeholder,
then reads and decodes off the main actor and fades in; one the person opens often is prepared a few
seconds after launch. No `UIImage(contentsOfFile:)` nor `Data(contentsOf:)` in a `body`, in the `init`
of a view or on the main actor.

## Pagination

Long lists load by **cursor, never offset**: an offset shifts under a list that changed between
two pages. Page size is sized to the screen, not the dataset; the server caps a page. Prefetch
before the end, well below the page size. A load-more row closes the list while there is more,
with a retry once a page failed. **A page asked before a reload is never appended to the list that
replaced it**, and an edit deep in a list never shrinks it. The mechanisms that hold it
(generation token, reload keeping depth, patching a named row) are in the `ios-feature` skill as
a pattern to copy, not a requirement.

## Change notices

Every mutation goes through one helper that posts a single data-changed notice once the write
landed, carrying what changed when it is one row. Only screens listen; a page never subscribes.
Coming back to a tab asks nothing once the server has answered.

## Signing out leaves nothing of the account

Signing out, or deleting the account, cancels the local reminders that carry the reader's data,
ends the Live Activities and empties the widgets, beside the snapshots. Nothing is scheduled again,
at launch or from a local journal, while nobody is signed in. A generic notification that names
nothing of the account may stay. Unit test: sign out, then relaunch, nothing pending.

## Previews and tests

Every view has a `#Preview`: atoms, molecules, organisms, pages, one per state that matters.
Fixtures sit beside their type as `static let preview` or in `{Domain}Fixtures.swift`; tests reuse
them. A view that resists previewing is a design smell: pull the pure part out. Previews check
how a view looks; unit tests check what the app decides: ViewModels with an inline fake client
(state after a load, after a failure over rows and over nothing, a stale page dropped, a row
patched), and pure functions on models. Never a test of a SwiftUI `body`. A cached ViewModel takes
a no-cache option in tests. The unit test target runs in `build-ios`: before every release, and by
hand at any time ([12-ci.md](12-ci.md#rules)).

**In a UI test (XCUITest), the keyboard is given back to the field before a button is tapped.** Typing
probably folds the keyboard on screen, as a hardware one does, and the next tap brings it back and moves the
button: the tap is lost now and then. One shared function types, checks the field's value, then taps the
field; every page goes through it. The caret may have moved, so nothing more is typed there without placing
it again. Never a second tap on the button, which would hide a real defect, and no assertion is removed.
The script that runs the suite exports the captures of a scenario green on its second try too, or the
cause of the first is lost.

## Design conventions

- Screens showing the same kind of object compose the same shared parts (the read-only header,
  labelled info rows, the status banner); only known fields are drawn; never a bespoke layout.
- An upcoming or announced date is orange, an available one green. A destructive button's icon is
  red too (a row label style keeps it accent blue unless coloured).
- Icons beside a title and a description sit at the **top** of the row, never centred.
- **No hint text under sections**: no footer explaining a picker. A message that matters in one
  state is a row inside the section, shown only in that state.
- Toolbar actions are icon-only, titles kept for VoiceOver; cancel on the left, confirm on the
  right.
- A tappable row answers on its whole width: a `.plain` button whose label carries
  `.contentShape(.rect)`, set in the row view. Never `onTapGesture` in place of a button.
- Native components, no custom re-skins.
- **Accessibility**: every icon without text carries a label; every component is checked once
  at the largest Dynamic Type size (text wraps, nothing is clipped, nothing overlaps); colours
  never carry a meaning alone (orange and green dates also say it in words).
- **Every element has its empty state**, designed with it: a neutral element with an icon,
  pleasant to look at. A section that matters keeps its place with it; a minor one may hide when
  empty, as a stated choice. A default state never looks blank because nothing is selected.
- **Blur, never darken**: text over an image sits on a blurred copy of the image melting in from
  the bottom (a masked blur), never a black or opacity gradient. At most a faint text shadow.
- A `Menu` never sits inside a `GlassEffectContainer` next to other buttons: a moving touch on a
  row over a neighbouring button is dropped and nothing fires. Test a menu row with a
  `touch_path` drifting 4 to 5 pt over about 120 ms, never a plain `tap`, which hides the bug.

## Buttons: act at once, or the ring

Two kinds of button, never mixed (rule stated 2026-12-08):

- **A button that needs no answer acts at once.** Adding to a list, marking read, a favourite, a
  follow, a suggestion taken: the done state is drawn on the tap (after a menu has folded, about
  450 ms), the request leaves behind it, and a refusal puts the old state back with a shake and
  an error haptic. No ring, never a wait. It is a plain `Button` updating local state
  optimistically, or `AsyncToolbarButton(showsRing: false)` in a bar.
- **The ring is only for a button whose next step waits on the server**: it verifies something
  (a save in a sheet, a sign-in, a connection, a payment) or opens a page with what comes back
  (a scan, an import). There, one working state for every button of the app, as the App
  Store's "Get": `AsyncButton` / `AsyncToolbarButton`, or `.actionWorking(isWorking)` on the
  button with its label in `WorkingLabel` (a list row: `WorkingAccessory` trailing). Never greyed
  and never `.disabled` while it works: taps are ignored, the look stays. Nothing shows for a
  call shorter than 300 ms; once shown, the ring stays 0.5 s at least. A capsule may contract
  into a circle around the ring; a round button, a bar button or a row keeps its size and only
  swaps its icon or accessory for the ring.
- **Never the system `ProgressView` inside a button.** Page and list loaders keep theirs.

## Scrolling performance

Scrolling holds on the oldest supported iPhones, as Apple's own apps do: GPU and main-thread cost
is a budget on every scrolled screen. Hitches are measured on a phone, in Release, never judged on
the simulator; say plainly when old phones were not measured. The techniques and the measure: the
`ios-feature` skill.

## Screen patterns

The shapes every app repeats (a list row, a detail page, a tab's main screen, a form or a sheet
that asks something) are described once, in the `ios-feature` skill, and built from the app's
`Shared/Components/`. A new screen of one of these kinds follows its pattern.

## Shared components

The pure atoms, molecules and styles that carry no business meaning are seeded by the template
into the app's `Shared/Components/`, each with its preview: `AsyncButton`,
`AsyncToolbarButton`, the working state (`WorkingRing`, `WorkingLabel`, `WorkingAccessory`,
`.actionWorking`), `ToolbarIconButton`, `EmptyState`, `LabeledInfoRow`, the row and caption
label styles, `Copyable`, the edge-to-edge separator. A fix to one of them, or a component that
turns out generic, goes into the template in the same task, so the next app starts with it.
Organisms (a book row, a cover tile) stay in their app: they carry the product.

**Not shipped yet**: a shared Swift package (`PolyformsUI`, versioned by tag, tracked by
Renovate, with a catalogue app showing every component in every state) is the target. Until it
exists, no app depends on it and the template is the shared copy.

## Build and capture

```bash
bun run ios:build
```

- Before a commit that touches `ios/`, `bun run ios:release-check` compiles Release for a
  generic device, unsigned, and prints only the error lines. Every other build (Debug, the
  simulator, the pull request build) compiles Debug, so code that uses a `#if DEBUG` symbol
  outside its block passes them all and breaks the nightly archive. It reuses the usual derived
  data and waits for the shared build slot (`build/build-slot-1.lock`).
- In CI, every `xcodebuild` step tees its log and, on failure, turns the error lines into
  `::error` annotations with `scripts/xcode-errors.sh <log> --annotate`: they show at the top of
  the failed run, where a truncated log view cannot hide them. The same script without
  `--annotate` reads a downloaded job log locally.
- Never clear the build cache to unblock a broken build; diagnose the cause.
- A build into a fresh derived data path needs `SWIFT_ENABLE_EXPLICIT_MODULES=NO` when Sentry's
  import fails on CoreTelephony. Screenshot builds reuse the default derived data, or the
  worktree's fixed one, never a new path per build
  ([15-tooling.md](15-tooling.md#derived-data-and-disk)).
- `DEVELOPER_DIR` is required when `xcode-select` points at the Command Line Tools.
- A fresh worktree lacks the gitignored generated client, secrets file, Firebase plist and
  package resolution: copy them from the main checkout.
- Apollo codegen is the CLI bundled in the package checkout under derived data, not on PATH; after
  a `.graphql` change, run it before any build or install. Loop until the namespace file exists.

## Physical device

The install on the person's phone closes a push, not a task: one install for everything the push
carried, by the session that pushed, without asking.

- **The push started a Deploy**: install once it is green. Installing earlier ships an app against
  a server that does not have its changes yet.
- **It started none** (the app alone changed): install right after the push.
- **A phone that does not answer** is said in the report, with what is left to install. The push
  itself is done.

A session that has not pushed installs only when the person asks for it, or to capture a screen
they validate. It says so when `main` holds server changes that wait: the app would run against
a server that lacks them.

A build behind `origin/main` never goes on the phone: the install scripts run
`scripts/require-current-main.sh` first, which refuses while the checkout lacks a commit of
`origin/main`. Rebase, then install; the phone keeps the last build installed, and an older one
takes back what main has shipped.

Clean tree: run the install script in place. Dirty tree with another session's work: build HEAD
from a worktree. Run the API codegen first after a schema change. Relay the raw build and install
output; no success claim without it.
