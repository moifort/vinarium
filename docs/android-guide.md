# Android Guide

> The portable rules live in [stack/rules/19-android.md](../stack/rules/19-android.md). This guide keeps the project-specific detail.

The Android app mirrors the iOS app: screens are designed and validated on iOS, and Android follows
file for file. `android/` is written by the nightly catch-up
([docs/ops/android-catch-up.md](ops/android-catch-up.md)) and at a release, never during feature or
fix work.

## Stack

- **Kotlin, Jetpack Compose**, minSdk 29, target SDK 37, JDK 21
  (`JAVA_HOME=$(brew --prefix openjdk@21)/libexec/openjdk.jdk/Contents/Home`). Versions are in
  [`libs.versions.toml`](../android/gradle/libs.versions.toml).
- **Apollo Kotlin** reads the iOS operation documents (`ios/Vinarium/Features/*/GraphQL/*.graphql`)
  and `shared/schema.graphql`: an operation moved or renamed on iOS changes the Kotlin classes.
- **Firebase Auth** with Google sign-in through Credential Manager, the only way in.
- **Firebase Analytics**, the same events as iOS, off in debug and without an advertising id.
- **Sentry** in a release build that was given its DSN and installed by Google Play, never otherwise.

## The mirror

| iOS | Android |
|---|---|
| `ios/Vinarium/Shared/…` | `android/app/src/main/java/com/polyforms/vinarium/shared/…` |
| `ios/Vinarium/Features/Auth/LoginView.swift` | `…/features/auth/LoginScreen.kt` and its pure `components/pages/LoginPage.kt` |
| `components/{organisms,pages}/X.swift` | `components/{organisms,pages}/X.kt` |
| `XAPI` | `XClient` interface with a `live` implementation |
| `@Observable` view model | a class of `mutableStateOf` fields, suspend actions |
| `navigationDestination` | `currentNavigator.push { Screen(…) }` |
| `.sheet`, `.alert`, `.confirmationDialog` | `SheetHost`, `MessageAlert`, `ConfirmationAlert` (`platform/Sheets.kt`) |
| `Form` with its bar | `FormPage`, its `FormSection`s and rows (`styles/Forms.kt`) |
| `Task {}` that outlives its screen | `appScope.launch` |
| SF Symbol names | the same names, through `Symbol("…")` (`styles/Symbols.kt`) |
| `String(localized: "Cave")` | `L("Cave")`, the same French key |

Everything under a `components/` folder is pure, and every file declaring a composable ends with a
`@Preview` inside `PreviewSurface`. `scripts/check-android-components.ts` enforces both.

## Checks

```bash
cd android && ./gradlew :app:lintDebug :app:testDebugUnitTest :app:assembleDebug :app:assembleRelease :app:assembleE2e
bun scripts/check-android-components.ts
bun scripts/android-strings.ts --check
bun test --isolate android/e2e
```

[Build Android](../.github/workflows/build-android.yml) runs all but the last, which belongs to
[End-to-end scripts](../.github/workflows/test-e2e-scripts.yml). A lint error is fixed at
its cause, with no baseline. The release build is there for R8, which removes what only reflection
reaches. The last command reads the end-to-end flows: a text they look for must be one the app says. A
port that changes a label or a journey changes its flow in the same pull request
([docs/e2e.md](e2e.md#on-android)).

## Copy

`bun scripts/android-strings.ts` writes `assets/strings.json` from the iOS catalogue. The sentences
only Android says (Google where iOS says Apple, Play where it says the App Store) are in
`assets/strings.android.json`, kept by hand in every served language. `--check` refuses an `L("…")`
whose key is in neither. `bun scripts/port-texts.ts` lists the texts iOS shows and Android never
names: a wanted difference goes to `android/texts-not-ported.json` with its reason.

## Checking a screen

A debug build opens a page from its fixtures, without signing in:

```bash
adb shell am start -n com.polyforms.vinarium.app/com.polyforms.vinarium.MainActivity --es preview login
```

`preview` takes the names listed in `DebugPreviews.kt` (`login`, `onboarding-name`, `app`…);
`--es appearance dark` forces the theme.

## Oldest supported version

`GET /app-config` carries `minimumSupportedAndroidBuild` beside the iOS floor, compared with
`versionCode`. Both live in [`app-support.ts`](../server/system/app-support.ts).

## Parity

What is ported, in the order the nights follow: a screen comes after those that lead to it.

| # | Part | iOS | State |
|---|---|---|---|
| 0 | Shell: launch, update screen, sign-in, tabs | `ContentView`, `Shared`, `Features/Auth` | Porté (6daabeaa) |
| 1 | Onboarding | `Features/Onboarding` | Porté (6daabeaa) |
| 2 | Settings: profile, sign out, account deletion, cellars, import and export, changelog, feedback | `Features/Settings` | Porté (9bbc1e3c) |
| 3 | Subscription wall, read-only cellar, offer; nothing to buy before Google Play (`SubscriptionStore.offers`) | `Features/Subscription` | Porté (9bbc1e3c) |
| 4 | Bottle and label drawings | `Shared` | Porté (9bbc1e3c) |
| 5 | Wine list, filters | `Features/Wines` (`WinesScreen`, `WineList*`) | Porté (9bbc1e3c) |
| 6 | Wine page: facts, tastings, comments, prices, attachments | `Features/Wines` (`WineDetail*`, the rest) | Porté (9bbc1e3c) |
| 7 | Cellar: grid, slots, several cellars, the creation the settings open | `Features/Cellar` (`Cellar*`, `NewCellar*`) | Porté (9bbc1e3c) |
| 8 | Moving bottles, journal | `Features/Cellar` (`BottleMove*`, `Move*`, `Journal*`) | Porté (9bbc1e3c) |
| 9 | Home (its bar holds the settings already) | `Features/Dashboard` | Porté (9bbc1e3c) |
| 10 | Search | `Features/Search` | Porté (9bbc1e3c) |
| 11 | Scan: camera, reading, review form | `Features/Scan` | Porté (9bbc1e3c) |
| 12 | Household: invitation, members | `Features/Settings` (`Household*`, `Invitation*`) | Porté (9bbc1e3c) |

## Before anyone can sign in

Sign-in needs settings only the owner can create:

1. In the Google Cloud console of `vinarium-prod`, a **web** OAuth client, with
   `https://vinarium-prod.firebaseapp.com/__/auth/handler` as its redirect address. Its id and
   secret become the repository secrets `GOOGLE_OAUTH_CLIENT_ID` and `GOOGLE_OAUTH_CLIENT_SECRET`.
2. The repository variable `ANDROID_CERT_SHA1`: a JSON list of the SHA-1 of the signing keys, the
   debug key first (`./gradlew :app:signingReport`, without its colons).
3. In the same console, an **Android** OAuth client per signing key: the package
   `com.polyforms.vinarium.app` and that key's SHA-1. Nothing in the app names it, but Google only
   answers an app it recognises by this pair. One exists for the debug key; the upload and Play
   signing keys need theirs. While the consent screen is in testing, only its listed testers sign in.
4. A Deploy started by hand (`gh workflow run deploy.yml`), since a push only applies Terraform when
   `infra/` changed: [`infra/android.tf`](../infra/android.tf) registers the app in Firebase and turns the
   Google provider on. While the secrets are blank it registers the app alone.

A local build then needs `android/app/google-services.json` (downloaded from the
Firebase console) and `-PgoogleWebClientId=<web client id>`. Without them the app still builds and opens its
previews, which is what CI does.

## Google Play

Nothing is set up: no Console app, no upload key, no `release-android.yml`. It would start on every
`v*` tag, so it is added only with the rest of the
[stack's Play list](../stack/rules/19-android.md#google-play).
