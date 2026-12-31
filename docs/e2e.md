# End-to-End Tests

> The portable rules live in [stack/rules/07-appstore.md](../stack/rules/07-appstore.md). This guide keeps the project-specific detail.

## Overview

The user journeys, replayed against the whole product every night and before every App Store release: the real app on a simulator and on an Android phone, the real Nitro backend, and Firebase emulators standing in for Firestore and Auth.

```
Firebase emulators (auth :9099, firestore :8080)   ← the only storage and identity
  └─ Nitro dev server :3000 (NITRO_SCAN_STUB=1)    ← the real backend
       ├─ iPhone simulator                          ← the real app, driven by XCUITest
       └─ test Pixel                                ← the real app, driven by Maestro
```

No scenario reaches production. The emulators start empty and are discarded when the run ends, so there is no reset endpoint, no library to maintain in the cloud project, and no AI quota spent.

What the emulators cannot prove, that the deployed service answers, is left to **one short flow against production** at the end of each night: an account created, its home seen, the account deleted, with no invitation and in under three minutes ([Android](../android/e2e/flows/smoke-prod/01-prod-smoke.yaml), [iOS](../ios/e2e/flows/smoke-prod/01-prod-smoke.yaml)). It needs what only the owner can give, and is skipped without it:

| | What it needs |
|---|---|
| Android | the repository secrets `ANDROID_E2E_GOOGLE_SERVICES_JSON` (the Firebase app of the e2e build) and `ANDROID_DEBUG_KEYSTORE` (the debug key Firebase trusts), and the test Google account on the phone |
| iOS | `~/Code/.vinarium-e2e.env` on the Mac (mode 600): `VINARIUM_PROD_SMOKE_EMAIL` and `VINARIUM_PROD_SMOKE_PASSWORD`, and that email in the repository secret `TEST_USER_EMAILS` |

```bash
./scripts/e2e.sh
```

Requires `bun`, Xcode, and a JDK for the Firestore emulator (`brew install openjdk` — the script finds Homebrew's keg-only install on its own, no profile to edit).

A run takes about 9 minutes, 6 of them in the scenarios. They share one emulator run — each test signs in with an account of its own, so none sees another's cellar.

## What the scenarios cover

### Cellar — `CellarFlowTest`

The main journey, a new account taken through the product end to end:

1. **Onboarding** — prénom, cellar dimensions, finish (`completeOnboarding` provisions the grid)
2. **Scan** — the bundled label photo, the review form, add to cellar (`scanBeverage`, quota, `addBeverage`)
3. **Placement** — slot A1, confirmation (`placeBottle`)
4. **Cellar** — the bottle is there, its detail shows the cellar section
5. **Wine list** — the bottle is listed and opens
6. **Dashboard** — the bottle count reads 1, the journal shows the entry
7. **Consumption** — remove from the cellar with 5 stars and a note (`consumeBottle`)
8. **Favorites** — flag it from the detail menu, then find it under the favorites filter (`recordTasting`)
9. **Deletion** — deleting it removes it from the list (`deleteBeverage` cascades)

### Favorite — `FavoriteFlowTest`

Scan, flag the bottle favorite from the form's inline toggle, save without placing it, then find it under the favorites filter and in the dashboard's favorites section.

### Gift — `GiveAsGiftFlowTest`

Scan, place, then give the bottle away with a recipient name. It leaves the cellar, stays in the full list, and its detail shows the "Offert" section. Note that the **Offerts** filter is not involved: it holds bottles _received_ as a gift (`gift.received`), not given ones.

### Recommendation — `RecommendationFlowTest`

Scan, fill "Conseillé par", save, then find the bottle under the recommended filter with its recommendation section.

### Scan into a cellar — `ScanIntoCellarFlowTest`

From an empty cellar's button: with slots, only the slot is asked; in a cellar without slots, nothing is. Then from the add button with that cellar on screen, where the popup names it.

Together they cover nine domains: user, beverage, cellar, journal, dashboard, tasting, quota, gift, recommendation.

Out of scope, and still manual before a release: Sign in with Apple, in-app purchases, and the real Gemini scan.

Run a single scenario with:

```bash
E2E_TESTS=VinariumUITests/GiveAsGiftFlowTest ./scripts/e2e.sh
```

## How the pieces fit

### Signing in without Apple

`SignInWithAppleButton` opens a system sheet XCUITest cannot drive, so an end-to-end run never uses it. [`UITestEnvironment`](../ios/Vinarium/Shared/UITestEnvironment.swift) — compiled only in Debug, so absent from the App Store archive — reads two launch arguments, points Firebase Auth at the emulator and creates the account:

```
-uiTestAuthEmulator 127.0.0.1:9099
-uiTestAccount      e2e-<uuid>@vinarium.test
```

Each test gets its own random address, so two tests in one run never share a cellar. The server URL rides `-serverURL`, which `APIClient` already reads through `UserDefaults`.

On iOS, the emulators run under the project id read from `GoogleService-Info.plist` (`vinarium-prod`). That is deliberate and harmless: a Firebase ID token carries its project as audience, so `verifyIdToken` would reject a token minted under any other name. The emulators are local processes; only the name is shared.

### Not calling Gemini

`NITRO_SCAN_STUB=1` makes `Scan.scanWithCache` answer with a fixed label instead of calling the models. The models cost money, take seconds and never answer twice the same — none of which a release gate can rely on. The real scan path stays covered by `server/domain/scan/scan.int.test.ts`.

The short production flow reaches no paid call either: its account never holds Premium, and the server
refuses every paid step to an account without it (`reserveScans`, `reserveLookups`, `planOf`), the
nightly price pass included. An account of `TEST_USER_EMAILS` given Premium, or joined to a household
that has it, would lose that: the refusal then has to know the test account
([09-backend.md](../stack/rules/09-backend.md#end-to-end-tests-pay-nothing)).

### Not writing to production

`scripts/e2e.sh` exports `FIRESTORE_EMULATOR_HOST` and `FIREBASE_AUTH_EMULATOR_HOST`, and refuses to start the server if either is missing. Without them, `initializeApp()` connects to the real project and the run would write test bottles into production.

## Every night, and before a release

| | Where | When | Runner | Procedure |
|---|---|---|---|---|
| iOS | the Mac hub's iPhone 17, started by pi6 | `e2e-ios`, 06:30 | [`ios/e2e/run.sh`](../ios/e2e/run.sh) | [ops/e2e-ios.md](ops/e2e-ios.md) |
| Android | the test Pixel plugged into pi6 | `e2e-android`, 08:00 | [`android/e2e/run.sh`](../android/e2e/run.sh) | [ops/e2e-android.md](ops/e2e-android.md) |
| iOS, before a release | a GitHub macOS runner | [`e2e.yml`](../.github/workflows/e2e.yml) | `scripts/e2e.sh` | below |

Both routines repair until the whole suite is green. They run after Boukin's, on the same simulator and
the same phone, under the same locks. Their hours are in [`stack.config.json`](../stack.config.json).

`e2e.yml` is the first job of [`release-ios.yml`](../.github/workflows/release-ios.yml), where the build-and-upload job declares `needs: e2e`: a red scenario stops the release. It is also played by hand (`gh workflow run e2e.yml --ref <branch>`), which is how a repair proves itself before its merge.

The release fires on a tag that is already pushed, so a failure there means fixing and re-tagging: look at the last night before tagging. **e2e_only** on the release workflow plays the scenarios and stops there.

## On Android

After the flows, with `E2E_MONKEY=1`, the monkey: 3,000 random events in the e2e app, against the same local stack, its seed being the date. It is off by default: the Pixel is a personal phone, and random keys and gestures can start its owner's audiobook player and lose their place. The keys are off and the shade is closed in every whole run, but it stays off until a run watched with the owner shows that nothing starts.

`E2E_COMMAND='<command>' scripts/e2e.sh` starts the same emulators and the same server, then plays that command instead of the iOS scenarios. It needs neither Xcode nor macOS. `android/e2e/run.sh` uses it on pi6 to play the Maestro flows of [`android/e2e/flows`](../android/e2e/flows): one for each iOS scenario above, named after what it covers, then the ones below, which visit the rest of the app and have no iOS counterpart.

| Flow | What it visits |
|---|---|
| `52-review` | The review page: the photo, leaving with and without saving, a bottle found by its name, rating, company, drinking window, tasting note, giver, then the wine page that says it all |
| `55-wine-page` | The wine page: rating, comment, company, attachment sources, place editor, edit form, recommendation |
| `57-move-and-journal` | The move sheet (free slot, exchange, free slot filled), the free slots and the search of the cave, a bottle taken out from its card, the journal and its filters |
| `60-several-bottles` | One photo of several bottles: correction, line set aside, placement one by one, summary |
| `65-home-lists-search` | The home's figures, first card and favourite, the app's search and its chips, the list's modes, filters and sort |
| `70-cellars` | A cellar added from a cooler model, renamed, resized, deleted; a grid that refuses to shrink under a bottle |
| `75-settings` | Premium, release notes, feedback, export to a file, import back, sign-out |
| `80-household` | An invitation revoked, a wrong code, a second account joining by the link, the shared cave, a member removed |
| `85-delete-account` | The account deleted, then signed in again and empty |

What no flow reaches, and why: the subscription wall and a purchase (the stub grants Premium), Google's sign-in sheet, a real Gemini scan, an attachment's upload (Cloud Storage has no emulator in this stack), the photo library and the contacts (the phone's own, never picked from), the pages that open another app (mail, maps, browser), the search of a place on the map (the network), a price trend and the "Il y a un an" shelf (they need past months), the undo of a move (under two seconds), and the screen that asks for an update.

- **The build** is the `e2e` build type: the debug app under its own id (`com.polyforms.vinarium.app.e2e`), beside the owner's. Build Android keeps it as the artifact `vinarium-e2e-apk`.
- **Signing in** goes through [`E2eApplication`](../android/app/src/e2e/java/com/polyforms/vinarium/E2eApplication.kt), compiled in that build type alone: it creates the account named by the launch's `e2eAccount` extra on the Auth emulator. The Google sheet is never opened. The `e2eLink` extra hands an invitation link to that same launch: opened by the system, it could go to the owner's app, which answers the same links.
- **The network** is the phone's own loopback, carried by the cable (`adb reverse`). That build may speak clear text to `127.0.0.1` and to nothing else.
- **The project id** is `demo-vinarium`: the `demo-` prefix makes the emulators refuse to reach any real resource.
- **The camera** photographs whatever stands before it: the stubbed scan answers with the same label.
- **The texts** are the French ones, looked up by [`flows.unit.test.ts`](../android/e2e/flows.unit.test.ts) in the app's own tables, so a label that changes turns the pull request red, not the night.

## Debugging a failure

- CI uploads `build/e2e.xcresult` as an artifact on failure — open it in Xcode to see the screenshot at the point of failure.
- The script prints the last 50 lines of the server log when the tests fail; the full log path is printed at startup.
- To watch a run locally, open the emulator UI at http://localhost:4000 while it runs.
- A failure on the very first step ("Onboarding never appeared") is almost always sign-in: check the server log for a 401, and that the emulators came up under the right project. A keychain error (`-34018`) there means the app was built without signing — a simulator build must keep its ad-hoc signature, or Firebase Auth cannot write its session.
- "Multiple matching elements found" is usually a `confirmationDialog`, which lists each button twice in the accessibility tree — query it through `firstMatch`. Conversely, items of a `Menu` carry no accessibility identifier at all and have to be matched by label.
- The cellar title follows the selected chip. Match `cellar-title` independently of the name.
  Open the journal with `cellar-journal` and wait for `journal-title` in the sheet. To create
  a cellar, use `add-cellar-button` in Settings → Cellars, then return to Caves and select it.
- Typing into a pre-filled field is the other classic: tapping it drops the caret mid-word, so deletes only eat what is left of it and the new value lands inside the old one. Tap past the last character, then assert what the field ends up holding — the failure otherwise surfaces three steps later as "bottle not found".
- A field further down a `Form` does not exist in the accessibility tree until it is scrolled into view; `app.scrollTo(_:)` handles it.
