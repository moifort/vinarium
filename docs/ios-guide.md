# iOS Development Guide

> The portable rules live in [stack/rules/10-ios.md](../stack/rules/10-ios.md). This guide keeps the project-specific detail.

## Tech Stack

- **SwiftUI** with iOS 26.0 deployment target
- **Swift 6** with strict concurrency
- **Apollo iOS** (via SPM) — the app talks to the backend over GraphQL
- **Firebase Auth** — requests carry a Firebase ID token
- **Sentry** for crash reporting and performance monitoring

## Project Structure

```
ios/Vinarium/
├── VinariumApp.swift           # Entry point + Firebase/Sentry init
├── ContentView.swift           # Root view
├── Assets.xcassets/            # App icon, accent color
├── Generated/GraphQL/          # Apollo codegen output (schema types + operations)
├── Shared/
│   ├── APIClient.swift             # Base URL + REST helper
│   ├── GraphQLClient.swift         # Apollo singleton (Firebase Bearer auth)
│   ├── FirebaseTokenInterceptor.swift # Injects Authorization: Bearer <ID token>
│   ├── ErrorReporting.swift        # Sentry error reporting
│   ├── Secrets.swift               # API tokens (gitignored)
│   └── Components/                 # Cross-feature reusable atoms
│       ├── WineColorBadge.swift
│       ├── StarRatingView.swift
│       └── LabeledInfoRow.swift
└── Features/                   # Feature modules
    └── {Feature}/
        ├── {Feature}View.swift        # Coordinator: owns the ViewModel, NavigationStack, sheets, domain→primitive mapping
        ├── {Feature}Models.swift      # Swift model structs (Wine, UserWineDetail …)
        ├── {Feature}API.swift         # Feature API enum (wraps GraphQL operations)
        ├── {Feature}ViewModel.swift   # ViewModel
        ├── GraphQL/                   # .graphql query/mutation operation files
        └── components/
            ├── pages/                 # Pure, previewable screen layouts (bindings + primitives + closures)
            ├── organisms/             # Composite sections, forms, content views
            └── molecules/             # Small composed views (rows, badges)
```

Two layers split the "screen": the feature-root **`{Feature}View`** is the coordinator (it owns the `@State` ViewModel, the `NavigationStack`, sheet presentation, and maps domain models to primitives), and **`components/pages/{Feature}Page`** is a pure presentational view driven only by bindings, primitive data, and closures — so the whole screen stays previewable without a running server. `ContentView` wires the `{Feature}View` coordinators together.

Xcode uses `fileSystemSynchronizedGroups`, so new files are picked up automatically — no manual project edits.

## Bottle artwork and landscapes

The dashboard and detail page choose artwork offline. Wine uses the appellation, region and
country matcher in `VineyardAtlas`. For other drinks, the keys in
[`beverage-artwork.json`](../ios/Vinarium/Resources/BeverageArtwork/beverage-artwork.json)
come from the raw values of `BeverageType` and `BeverageSubtype`. Beer and spirits each have
an `other` fallback. Cider, sake and other drinks use one landscape and one bottle per type. The generated scenes illustrate a style. Only the record's own
fields supply the origin shown to the user.

Each landscape has a 1206 × 1206 WebP and two colours for the sky and ground on the home
screen. Several entries can share a file, including the Savoie and South West France
landscapes in the wine atlas. Resource names must be unique in the app bundle.

For wine, spirits and beer, the single and multi-bottle scans share `LabelTraitsFields`.
The app sends those observations back with the beverage. It draws the bottle locally
from the saved values, without another vision request. A typed description has no
photographic evidence and supplies no traits.

Resolve the container separately from the printed label. A label's outline or typeface
cannot identify a bottle's shoulders. Use the observed silhouette, glass tint, visible
liquid, closure, closure colour, neck band, fluting and base thickness independently.
`#ffffff` means clear glass. An absent value means unknown, including on older records.
For missing details, use the regional wine family or the drink subtype. All 30 silhouettes
are drawn locally. The renderer never needs pixels from the scan. Use a value only when
the feature is visible with confidence. For a frontal, complete bottle, widths, shoulder
positions, closure height and label placement are integer percentages of the visible
height from cap to base. Label width alone is relative to the glass width at the label.
Leave measurements absent for partial views. A blurred label can retain a reliable
silhouette with `unreadableLabel` and use the regional paper and ink. A close-up can
retain the type and colours while leaving the container unknown. An existing photo
request reads these attributes. This increases token usage without adding calls,
background jobs or a backfill.
The paper itself is observed too: its cut, a colour band and where it runs, the slant of the
title and whether it is gilded.

A bottle is a photograph taken on the phone. `Resources/Glassware` holds, for each silhouette, one
grey sheet of what light does in that glass: the way it travels in the glass and in the drink, what
the outside mirrors, how a paper laid there is lit. [`design/glassware`](../design/glassware/README.md)
traces them with Blender. The sheets hold no colour and no text.

| File | Role |
|---|---|
| `BottleContour` | The outlines, in millimetres of real bottles, and the box each one fills in the drawing |
| `BottleStudio`, `ScannedBottleShot` | Set the shot: the glass, the drink, the closure, and the papers drawn flat by SwiftUI |
| `BottlePhotograph` | Takes it: tints the glass, closes the neck, wraps and lights the papers. No SwiftUI, any thread |
| `BottlePlate`, `BottleGlassware` | One channel of light and its arithmetic, on Accelerate; the sheets and their measures |
| `BottleDarkroom` | Develops one bottle at a time off the main thread, and keeps the pictures |

- Never call `BottleShot.develop()` on the main thread: a view shows the picture `BottleDarkroom`
  already has, or asks for it in a task.
- Wine silhouettes are drawn at the same height, so only width tells them apart. Rhône follows
  Burgundy and Mosel the flute. `mouth` keeps short beers and spirits short. A scan that saw no
  bottle takes the usual one of its subtype.
- A scan bends the silhouette it matches to its own proportions: the neck stays within 0.9 to 1.12 of
  the real ratio and the shoulders within 18 units of the model.
- Change a shape in `BottleContour`, never in a view, then trace its sheet again: the free slot
  silhouette and the turning bottle use it too. `BottlePhotographTests` fails when a silhouette, a
  closure or a drink has no picture.
- Keep the resolved geometry and appearance in `Style.bitmapKey`, the key of every kept picture, and
  use the same label centre when cropping the bottle for a card.

In Debug, `-debugScreen drawnBottles` shows six distinctive profiles and `-debugScreen
scannedBottles` draws the scan fixtures through the same renderer and cache. Use `-debugScreen
labelMatch` to check the fallback when only the printed label was visible.

Drinks that are not wine and have no scan traits use the 480 × 900 WebP pictures of
`Resources/BeverageArtwork`, photographed whole with a paper free of words. `beverage-artwork.json`
gives for each the silhouette it was photographed from (`model`), the place of its `paper` in a
160 × 300 drawing and the room, face and ink of its `name` and `kind`, as shares of the paper.
The app writes both at runtime, on up to four lines for a long name. Keep names, subtypes, ages and
grades out of the images. `-debugScreen beerBottles`, `spiritBottles`, `otherDrinks` and
`longNamedBottles` show them all.

## Feature Pattern

### ViewModel

> Every network call shows a loading state (lists, buttons, sections) — never a silent fetch.

```swift
import SwiftUI

@MainActor @Observable
final class WineListViewModel {
    private(set) var wines: [Wine] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let page = try await WineAPI.list(/* … */)
            wines = page.items
        } catch {
            errorMessage = reportError(error)
        }
    }
}
```

Key conventions:

- `@MainActor` on all ViewModels
- `@Observable` (not `ObservableObject`)
- `private(set)` for published state
- Error reporting via `reportError()` (Sentry)

### The opening

The system launch screen (`UILaunchScreen` keys in `Info.plist`, no storyboard) is the bare
charcoal, `LaunchBackground.colorset`. The first SwiftUI frame is `LaunchCurtain`
(`Shared/Components/LaunchCurtain.swift`), on the same colour, with a wine label in the middle
(`WineLabel`): Vinarium dressed as a domaine on cream paper framed in a double gold rule, in words
only, with this year for its vintage. The label holds still, as on a bottle: all the movement is the wine's. Its words stay in French in every language, as on any French bottle. Behind it, `WineSurface` (`Shared/Components/WineSurface.swift`) fills the screen
with red wine seen from very close: a Metal fragment shader, a height field of warped noise coloured
by its height and slope, with no reflection, drawn every frame. Its source is compiled on the device, off the main thread,
the first time the curtain shows: the build needs no Metal toolchain, which Xcode 26 ships as a
separate download, and the wine fades in over the charcoal once the pipeline is ready. The curtain holds
until `AuthRoot` has something settled behind it: the login, the onboarding, the tabs on their
snapshots, or the blank screen a failed launch leaves. `AuthRoot` holds the curtain at least `LaunchCurtain.minimumHold`
from its first frame (long enough to see the wine move), then plays the exit (`revealing`), a dissolve
into the screen underneath, and drops the view. A sign-in from the login lowers it again for that account's launch query.

The login and the onboarding's welcome page show `BrandLogo`: the app icon's tilted glass
without its tile, rendered from `design/app-icon/BrandGlass.svg` (and its dark variant) into the
`BrandGlass` image set.

### Screens that reopen on their snapshot

A relaunch used to face an empty screen and a loader over a cellar that had barely changed. The
three tabs a user opens every time — the wine list, the dashboard and the cellar — now keep what
they showed last as JSON, through `SnapshotCache<Value>` (`Shared/SnapshotCache.swift`), in one
`snapshots/` folder of the caches directory. Each view model reads its snapshot **synchronously**
in `init`, before anything is asked of the network, so the screen is readable in the first frame.
The rule is in [stack/rules/10-ios.md](../stack/rules/10-ios.md).

| Screen    | Snapshot                             | What is written                                                                                                       |
| --------- | ------------------------------------ | --------------------------------------------------------------------------------------------------------------------- |
| Wine list | `[Wine]`, `WineListFilters.cacheKey` | Page 0 of each view, sort and filter combination, one file each, capped at one page however far the list was scrolled |
| Dashboard | `DashboardData`, `dashboard`         | The whole payload, after each successful load                                                                         |
| Cellar    | `CellarSnapshot`, `cellar-<id>`      | The cellar list and first page of cuvées (up to 200, so the whole cave) for the selected scope, after each full reload |
- **Versioned**: each cache is built with a `version`; a file carrying another one is ignored.
  Bump it whenever the snapshot's type changes shape.
- **Background refresh** keeps the rows readable while the request runs. The dashboard rolls
  its figures with `.numericText()`. The cellar refreshes on each return to the tab, showing
  the last successful result even when a cellar was empty. Unchanged results leave the rails
  still. Changed cards and slot labels animate in place over 300 ms. The slide between cellars
  is separate. A first load without a snapshot can show a loader.
- **Switching cellars** restores all unfiltered pages already loaded for that selection, including
  All, from the current view model. Only the first page is saved on disk for relaunch.
- **Switching view, sort or filter** reads the wine list's corresponding snapshot and shows it at
  once. Without one, the wine list keeps the rows on screen until the answer replaces them. The loader
  only ever shows over an empty list. After a mutation or a scan the wine list calls
  `reloadInPlace()`, which also keeps the rows.
- **A failure says nothing**: no error message, no "Réessayer" button. Rows already on screen stay
  as they were; an empty screen stays blank in a `PullToRefreshSpace`
  (`Shared/Components/PullToRefreshSpace.swift`), a scroll view the size of the screen so the
  pull-to-refresh can always be grabbed. A failed next page drops its `LoadMoreRow` until a pull
  reloads the list.
- **Cleared** by `SnapshotCaches.clear()`, from `AuthSession.signOut()` (account deletion goes
  through it) and from `UITestEnvironment` before a scenario signs in, so no run starts on the
  previous one's cellar.

Debug gallery (`-debugGallery`), under "Chargement": the cached list, dashboard and cellar whose
refresh failed.

### Home cellar statistics

`Dashboard.cellarStatistics` groups the household placements already loaded by the dashboard.
Every beverage occupies a slot, except in a cellar without slots, which counts in the bottles and
never in the capacity nor the free slots. The wine ring counts sparkling wines once, regardless of color,
and gives still wines without a known color their own group. Only known harvest years appear in
the chart. The app combines the per-cellar counts locally for “Toutes” and keeps both selections
inside `HomeCellarSection`. Above 72 slots the dots show a proportion while the figures stay exact.

The free slots' tile opens the cave tab on the selected cellar with “places libres” checked,
through a `CaveOpening` held by `ContentView` and taken once by `CellarView`. A cellar that is full,
empty or without slots opens unchecked. The household figures at the top (bottles, ready, value)
open every cellar, unchecked.

On a nonempty home, an unsaved primary grid shows a setup button in place of its capacity.
`Cellar.isConfigured` distinguishes the fallback grid from a saved 6 × 8 grid. The button opens
the existing resize flow for the same cellar, preserving placements and checking grid bounds.
Use `dashboardUnconfigured` in the debug gallery to exercise the button.

The debug gallery accepts `-debugScreen dashboard` for two cellars, `dashboardSingle` for one,
`dashboardCellars` for mixed contents and extreme capacities, and `dashboardEmpty` for a new home.
Use `dashboardRack` for 38 occupied slots out of 48, `dashboardLarge` for 1,248 bottles and
`dashboardDeep` for 12,345 bottles with a scrollable vintage chart. The compact ratio and
two-digit years keep full spoken labels for VoiceOver, including each vintage's bottle count.
The server must expose the new field before the app starts requesting it.

### Free slots of the cave

The line under the search field (`CaveToolsLine`) counts the free slots of what is on screen,
one cellar or all of them. Checked, it hides the bottles and leaves the free slots on their
rows. It stays checked from one cellar to the next and steps aside during a search. A full
cellar says so instead and shows its bottles; an empty one, or one without slots, has no
line. `CellarPage.Rails.build` works out the count with the rails. A slot is free only once
every bottle is loaded: until then the count comes from each cellar's `placedCount`, and
checking the line across the cellars loads the remaining pages first.

### Search of the cave

`CaveSearch` holds the tags of the field and the text typed after them, and answers from the
bottles loaded: no request leaves while typing. Tags of one family (drink, moment, place) add up,
families narrow each other. The first focus reads the rest of the cellar, since a bottle not
loaded cannot be found. `CellarPage.Rails.build` applies the filter and works out the tags to
offer in the same pass; only a tag that would find something is offered. A new drink goes in
`CaveSearchTag.Drink` with its label, its words in the served languages and its colour in
`CaveSearchTagLabel`.

### Cellar journal

The recent activity heading on Home and the round button beside the title of Caves present the same
sheet over the current tab. From Home, or from Caves showing every cellar, it spans the
household. From one cellar it is titled after it and asks `journalEvents` for its
`cellarId` alone; its rows then leave out the cellar's tag. A household's only cellar reads
the whole journal under its own name, because older movements never recorded their cellar and
the filter would hide them. The presenting tab keeps its own selection, search and free
slots. Opening the sheet goes through `CellarHistoryQuery`. The journal pages live in the sheet, outside the cellar snapshot.

The server returns one movement per bottle, newest first. Follow `endCursor` even if a
page has no matches for the selected direction. An empty filtered page alone cannot
establish that the journal has no entries or exits. When there is another page, hold
back the last day until its boundary is known so an exit count cannot be understated.
Limit automatic page requests when a filter has few matches.

Each entry keeps its own row. Multiple exits can share a row on the same local day for
the same cuvée, member and cellar. A beverage ID identifies a bottle. Compare cuvées
using the type, normalized producer and name, and vintage, as in
[`sameWineKey`](../server/domain/beverage/business-rules.ts). The member comes from
`actor.userId`. For a shared bottle the server can attribute the movement to its owner.

Use the movement's `cellarId` for identity and its recorded `cellarName` for display.
The server stores both sides of a transfer, including the names at that time. A rename
or deletion must not rewrite this history. A primary cellar can have an ID without a
name. The `hasSlot` flag determines whether to show a position. Older grid records
have no cellar ID. Keep their slots and leave those exits separate, even when only
one grid exists today. Never infer the source from the currently selected chip.

Home groups its last movements by `MovementPeriod`, written once above the first row of each
period, in calendar weeks. The rows show no date: VoiceOver reads the exact day. The journal
keeps its cards by day. Both draw their rows with `CellarActivityRow`, in its `compact` style
on Home and its `regular` one in the journal.

The journal, Home, wine timeline and scan results use the same `CellarTag`. Its
colour is a local visual aid. Keep the cellar's spelling and use the ID for grouping.
The palette cache remembers a colour per ID on this device. A name-only location
falls back to the known cellar list, then to a deterministic colour for that name.
An independent device or an emptied cache can assign a different colour.

Tapping a grouped exit lets the reader choose a bottle by location and time before
opening its details. A single movement opens the bottle directly.

Explain the sharing scope before someone joins a household. Members see the journal,
including movements that predate their arrival. Shared bottle details can show other
members' ratings, comments and favorites. Keep the invitation, sharing settings,
website, privacy notice and store descriptions consistent with the
[journal tests](../server/domain/journal/infrastructure/graphql/queries.feat.test.ts)
and [opinion tests](../server/domain/comment/infrastructure/graphql/comments.feat.test.ts).

The `VinariumTests` target exercises the grouping and pagination code with in-memory
pages. Select `-only-testing:VinariumTests/JournalTests` to run these checks alone.
The separate gallery test in `VinariumUITests/CaveGalleryTest` verifies the sheet
over a filtered cellar without a server.

### Cellars without slots

`CellarSummary.isOpen` marks a cellar whose bottles have no row and no column (a cupboard). The
server still ranks its bottles in `rowLabel` and `colLabel`, only to order them and to keep older
builds working: nothing shows them. Every place a bottle can be read is a `BottlePlace`
(`Shared/BottlePlace.swift`), a slot or a cellar's name, built from `hasSlot`; never print
`position` directly. Its icon is stacked bottles: `BottlePile` on the tiles and small plans, the
`bottle.pile` symbol in menus and lists, read by name through `Image(symbol:)`. Debug gallery: `cupboard` (`-debugCellar placard|vide|grilleVide`), `cupboardLayout`,
`cupboardPlacing`, `cupboardMove`, `cupboardSettings`, `cupboardDashboard`, `wineDetailCupboard`.

### Buy again

`Dashboard.rebuy` returns up to three distinct wines missing from every cellar in the
household. The viewer’s own favorites take priority, followed by their consumed tastings
rated at least four stars. The first page reuses the favorites shelf. Further pages scan
30 personal notes at a time and batch-load only unplaced records. Another member’s private
wine is never suggested. The server projection (version 5) and iOS snapshot (version 7) include
`isFavorite` and `estimatedPrice` (the wine's `purchase?.price` in EUR, possibly an estimate).

The horizontal rail fits two square cards and the edge of a third. A single wine takes the
full width. Accessibility text sizes stack the cards and allow captions to wrap. The price or
search tag sits in the top trailing corner. Favorites and ratings guide selection and
stay off the cards and purchase sheets.

`RebuyOffers` asks the authenticated dashboard for each shortlisted wine’s optional `offer`
after home has loaded. Only the producer goes to the public
[La Compagnie des Bonnes Bouteilles catalog](https://lacompagniedesbonnesbouteilles.fr/wp-json/wc/store/v1/products).
The backend checks the first 25 in-stock listings per producer, with a three-second timeout,
up to three producer lookups per home and eight concurrent requests per instance. Concurrent
lookups share one request. The in-memory cache holds 128 producer catalogs for six hours
or five minutes for empty results and failures.

The offer requires a single purchasable 75 cl bottle with an unambiguous producer, color,
cuvée and vintage in the title and attributes. An old year in the product URL is ignored.
A dated price from this French retailer is in EUR cents, including tax and excluding delivery.
The app formats it in the current locale, leaves the currency unchanged and never saves it
to disk. The card uses the offer for six hours after the check. Without a current offer
it shows a positive saved price via `Money.formattedFromEur`, then falls back to search.
The sheet shows the saved price under the wine name. A current offer puts the price
in the merchant link and keeps a comparison link below it. Otherwise search is the
only action. Web search remains available from offline snapshots.
Only tapping the web link sends the wine search to Google.

Before rolling out the backend, build the `tasting` composite index on `userId ASC, rating DESC`
from `firestore.indexes.json` and wait for it to be ready. Deploy the schema before releasing
iOS. Use `-debugGallery -debugScreen dashboardRebuy` for a rated favorite with both prices,
a four-star wine with an expired offer and a saved price, and a five-star wine with a zero
price and only web search.

### Wine details

`WineQuickActions` puts what is known above the history, on cards 112 pt high: the
cellar, the price, the tasting place, then a lone contact, two to a row. The last one
alone takes its whole row, and several contacts share the row after them. Accessibility
text sizes stack the cards. A recommendation with only a comment keeps its bubble and
still offers the action to add a name.

`CellarStockTile` draws the plan as tall as the card leaves it, the slots stacked on its
right, the cellar's name under them. `CellarPlan.Size` names each place a plan is drawn.

The remaining actions follow the comments, the tasting place among them while it is
unknown. Five form a row of three then one of two, four form two rows of two, two or
three share one row, and a single action takes one third of the width. The owner
can change the giver and recommender. Each viewer edits their own tasting group.
Only names travel to the API. Contact thumbnails stay in the local snapshot cache,
kept with the viewer, bottle and role. A missing thumbnail falls back to initials.

Wherever a person is asked, `PersonRow` offers the people already named on a bottle under
the field: `PersonField` for one name typed, picked or tapped, `PersonRow` alone where
several people are chosen. They come from `KnownPeople`, injected by `AuthRoot`. It opens
on what the iPhone kept, asks the `people` query when a field shows it and a bottle
changed since, and holds the only portraits shared between bottles, by exact name. A
sheet that saves people calls `remember` so they come first next time. A new field that
names someone uses these components and gives its `PersonRole`.

Before rolling out the backend, build the `tasting` composite index on `userId ASC,
contacts ASC` and wait for it to be ready. Deploy the schema before releasing iOS.
`consumptionSheet`, `recommendationSheet`, `giftSheet` and `wineEdit` show the shortcuts in
the debug gallery.

A recorded removal and a dated tasting have separate history rows, even at the
same instant. The slot belongs on the removal row. The tasting shows the rating
and first names. Use `wineDetailSolo`, `wineDetailOut` and `wineDetailActions`
in the debug gallery for the paired map, the tasting history and the empty actions,
`wineDetailPriceGift` for the full grid, `wineDetailUnplaced` and `wineDetailBare` for
a bottle without a tasting place.

### Coordinator (`{Feature}View`)

The feature-root `*View` owns the ViewModel and all side effects (loading, navigation, sheets), maps the ViewModel's domain models to the primitives its `Page` expects, and holds nothing presentational itself:

```swift
struct WineListView: View {
    @State private var viewModel = WineListViewModel()
    @State private var selectedWineId: String?

    var body: some View {
        NavigationStack {
            WineListPage(
                groups: mappedGroups,               // domain → primitives happens here
                isLoading: viewModel.isLoading,
                errorMessage: viewModel.error,
                onWineTapped: { selectedWineId = $0 },
                onRefresh: { await viewModel.load() }
            )
            .task { await viewModel.load() }
            .pushesDetail(item: /* selectedWineId */) { WineDetailView(wineId: $0.id) }
        }
    }
}
```

What a person opens to look at, a wine, is **pushed** on the opener's stack with
`.pushesDetail(item:)` (`Shared/Platform/PushedDetail.swift`), as Shiori pushes a book: the
system's Back button closes it, and the detail screen owns no `NavigationStack` and draws no Close
button. What a person does (take a bottle out, offer it, edit it, move it) stays a **sheet**.

### Page (pure, previewable)

The `Page` under `components/pages/` takes only bindings, primitives, and closures — no ViewModel, no API calls — and adds the navigation chrome. It renders in a `#Preview` with mock data:

```swift
struct WineListPage: View {
    let groups: [WineListContent.Group]
    var isLoading = false
    var errorMessage: String?
    var onWineTapped: (String) -> Void
    var onRefresh: () async -> Void

    var body: some View {
        WineListContent(groups: groups, isLoading: isLoading, onWineTapped: onWineTapped)
            .navigationTitle("Cave")
            .refreshable { await onRefresh() }
    }
}
```

### Primitive-First Views

Leaf views (atoms, molecules) receive only primitive types — never domain structs:

```swift
// Good — takes only what it displays
struct WineListRow: View {
    let name: String
    let color: WineColor  // simple enum without logic = tolerated
    let vintage: Int?

    var body: some View {
        HStack {
            WineColorBadge(color: color)
            Text(name)
        }
    }
}

// Bad — takes the full model (many fields, only 3 used)
struct WineListRow: View {
    let wine: Wine  // Don't do this
}
```

**Allowed types in leaf views:**

- `String`, `Int`, `Int?`, `Double?`, `Bool`, `Date?`
- Simple enums without logic (like `WineColor` — equivalent to a typed String)
- Closures (`() -> Void`, `(String) -> Void`)
- **Never** domain structs (`Wine`, `UserWineDetail`, `CellarBottle`)

### Item Pattern (5+ Parameters)

When a component needs more than ~5 parameters, define a nested `Item` struct:

```swift
struct WineListContent: View {
    let items: [Item]

    var body: some View {
        List(items) { item in
            WineListRow(name: item.name, color: item.color, vintage: item.vintage)
        }
    }
}

extension WineListContent {
    struct Item: Identifiable {
        let id: String
        let name: String
        let color: WineColor
        let vintage: Int?
        let isFavorite: Bool
    }
}
```

The mapping from domain models to `Item` happens at the **page level** (coordinator):

```swift
struct WineListPage: View {
    @State private var viewModel = WineListViewModel()

    var body: some View {
        WineListContent(
            items: viewModel.wines.map { wine in
                .init(id: wine.id, name: wine.name, color: wine.color,
                      vintage: wine.vintage, isFavorite: wine.isFavorite)
            }
        )
    }
}
```

### Atomic Design Layers

| Layer           | Location                             | Receives                                                     | Examples                                               |
| --------------- | ------------------------------------ | ------------------------------------------------------------ | ------------------------------------------------------ |
| **Coordinator** | `Features/{F}/{F}View.swift`         | Owns the ViewModel                                           | `WineListView`, `WineDetailView`                       |
| **Pages**       | `Features/{F}/components/pages/`     | Bindings + primitives + closures                             | `WineListPage`, `WineDetailPage`                       |
| **Organisms**   | `Features/{F}/components/organisms/` | Primitives or `Item` / domain struct at the mapping boundary | `WineListContent`, `WineEditForm`, `WineDetailContent` |
| **Molecules**   | `Features/{F}/components/molecules/` | Primitives                                                   | `WineListRow`, `LocationSection`                       |
| **Atoms**       | `Shared/Components/`                 | Primitives                                                   | `WineColorBadge`, `StarRatingView`                     |

**Atoms** in `Shared/Components/` are cross-feature. A molecule used in 2+ features should be promoted to `Shared/Components/`.

### Coordinator vs Page

The feature-root `{Feature}View` is the coordinator: it handles loading, error states, sheets, navigation, and the domain→primitive mapping, and is the only layer that holds the `@State` ViewModel and triggers API calls. The `{Feature}Page` it renders stays pure — bindings, primitives, and closures only — so it (and everything below it) is previewable. This is one layer more than a Page-owns-the-ViewModel setup, and the payoff is that the full screen layout previews without a server.

### Organisms as Mapping Boundaries

An organism like `WineDetailContent` can accept a domain struct when it's the **mapping boundary** — the point where the domain model is broken down into primitives for child sections:

```swift
struct WineDetailContent: View {
    let detail: UserWineDetail          // OK at organism level
    var onRemoveRequested: () -> Void = {}

    var body: some View {
        List {
            WineDetailHeader(name: detail.name, color: detail.color)       // primitives
            WineOriginSection(region: detail.region, country: detail.country) // primitives
        }
    }
}
```

The key: child sections within the organism only receive primitives.

### Edit Form Pattern

Extract edit forms into standalone organisms with a `Fields` struct:

```swift
struct WineEditForm: View {
    let initial: Fields
    let onSave: (UpdateRequest) async throws -> Void
    let onCancel: () -> Void

    @State private var name: String
    // … @State per field, initialized from `initial` via State(initialValue:)

    struct Fields {
        var name: String
        var color: WineColor
        // … all primitive values
    }
}
```

Benefits: previewable in isolation, testable independently, the parent page stays lean.

### Toolbar / navigation CTAs

Top-of-screen CTAs (navigation bars, sheet headers) follow one convention across the whole app:
**icon-only**, positioned by role. Never a text label — the `title` is passed only for accessibility
(VoiceOver), never rendered.

| Side  | Role                                              | Icon           | Placement             |
| ----- | ------------------------------------------------- | -------------- | --------------------- |
| Left  | Cancel / Close / dismiss                          | `xmark`        | `.cancellationAction` |
| Left  | Back (onboarding navigation)                      | `chevron.left` | `.topBarLeading`      |
| Right | Confirm / Save                                    | `checkmark`    | `.confirmationAction` |
| Right | Add                                               | `plus`         | `.primaryAction`      |
| Right | Secondary actions (view modes, sort, move/remove) | domain icon    | `ToolbarItemGroup`    |

Render every toolbar CTA through the two shared atoms in `Shared/Components/` — never an inline
`Button` with a visible label:

- **`ToolbarIconButton(title:systemImage:role:action:)`** — synchronous icon-only button for
  cancel / close / back and secondary actions. Applies `.labelStyle(.iconOnly)`; keeps `title` for VoiceOver.
- **`AsyncToolbarButton(title:systemImage:action:)`** — async confirm button; shows a `ProgressView`
  while the action runs, icon-only otherwise.

For a `Button`/`Menu`/mode-toggle that can't use these atoms, force `.labelStyle(.iconOnly)` yourself
and keep the `Label`'s text for accessibility.

### Tappable rows

A row that opens or triggers something is a `.plain` `Button` whose label carries
`.contentShape(.rect)`, stretched to the full width when its content is not: the whole row answers
the tap, never only its title. Set it in the row view itself (`SettingsRow`, `SuggestionRow`) so
every caller inherits it. Rule: [stack/rules/10-ios.md](../stack/rules/10-ios.md).

### Previews as Storybook

**Every view has a `#Preview`** — pages, organisms, molecules, shared atoms, private
sub-views of a file, and the feature-root coordinators. Preview names are dev-facing,
so they are written in **English** like the rest of the repo, even though the on-screen
copy inside them is French.

Everything from the page level down previews **without a running server**, since none
of it holds a ViewModel:

```swift
// The pure Page previews with inline data
#Preview("In cellar") {
    WineDetailContent(detail: UserWineDetail(id: "1", name: "Margaux", /* … */), onRemoveRequested: {})
}
```

The feature-root `{Feature}View` coordinator owns the ViewModel, so its preview is a
**smoke preview**: it renders the loading or empty state the canvas can reach on its own
and never proves the data path. Keep it cheap and never make it the place where a screen
is designed — that stays the `Page`'s job. Two coordinators need a nudge to get there:

- `AuthRoot` calls `FirebaseApp.configure()` first, because the canvas does not run
  `VinariumApp.init` and `AuthSession` traps on an unconfigured Firebase.
- `ScanView` renders its controls over an empty preview layer: the canvas has no camera,
  and `CameraView` wires no input in that case.

One documented exception: `OfferButton` (in `PremiumSheet`) has no preview, because
StoreKit's `Product` has no public initializer and cannot be built by hand. Anything else
that resists previewing is a design smell — pull the presentational part out rather than
skip the preview.

## GraphQL Client (Apollo iOS)

The app talks to the backend over GraphQL only. `GraphQLClient.shared` wraps Apollo's `ApolloClient`, pointed at `<baseURL>/graphql`, with a `FirebaseTokenInterceptor` that injects `Authorization: Bearer <Firebase ID token>` on every request.

Feature APIs are enums that wrap the generated operations and return the app's own model types, so ViewModels never touch Apollo generated types:

```swift
enum WineAPI {
    static func list(/* … */) async throws -> WinePage {
        let query = VinariumGraphQL.WineListQuery(/* … */)
        // execute, then map generated types → Wine
    }
    static func delete(id: String) async throws { /* mutation */ }
}
```

**Architecture:**

- `Shared/GraphQLClient.swift` — the Apollo singleton (Firebase Bearer auth, logging interceptor)
- `Features/{Feature}/{Feature}API.swift` — feature API enum returning app model types
- `.graphql` operation files in `Features/{Feature}/GraphQL/` — queries and mutations
- Generated types in `Generated/GraphQL/` — schema namespace `VinariumGraphQL`

**Codegen:** after changing the server schema, regenerate the SDL (`bun run generate:graphql`), then run `cd ios && apollo-ios-cli generate` (config `ios/apollo-codegen-config.json`). When adding a branded type, also update the custom scalar mapping under `Generated/GraphQL/`.

## Model Types

App model types are plain `Sendable` structs mapped from the GraphQL responses (Swift 6 requires `Sendable`):

```swift
struct Wine: Sendable, Identifiable {
    let id: String
    let name: String
    let color: WineColor
    let vintage: Int?
    // …
}
```

## Secrets Setup

Copy the examples and fill in your values:

```bash
cp ios/Vinarium/Shared/Secrets.swift.example ios/Vinarium/Shared/Secrets.swift
cp ios/VinariumUITests/Support/TestSecrets.swift.example ios/VinariumUITests/Support/TestSecrets.swift
```

## Build

```
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project ios/Vinarium.xcodeproj -scheme Vinarium \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.0' build
```

`DEVELOPER_DIR` is required because `xcode-select` points to the CommandLineTools. The simulator is iPhone 17, OS 27.0.

## Strings

The sentences are written in French in the Swift code, the catalogue's source language and the app's
development region, and `ios/Vinarium/Resources/Localizable.xcstrings` holds the six translations. After a
build, `bun run ios:strings` names every sentence the catalogue lacks, no longer needs, or holds without a
translation; `--write` syncs the catalogue. It reads `build/dd`, or the derived data `IOS_DERIVED_DATA` names.
`build-ios` runs the same check.

A name or a format that reads the same everywhere carries `"shouldTranslate": false`. A screen only debug
builds show is left out by its file, in `LEFT_OUT` of `scripts/check-strings.ts`.
