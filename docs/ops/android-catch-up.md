# Android catch-up: Vinarium's procedure

Complements [the shared routine](../../stack/routines/android-catch-up.md), which still applies in
full except where this page differs. The report is in French.

The Android app is being built: it signs in, reaches its tabs, and most screens say they are not
there yet. As long as the table of [Parity](../android-guide.md#parity) has a row « À porter », the
night builds the app before it follows iOS.

## While a row is « À porter »

1. Take the **first** row « À porter », alone. A row too big for one night is cut where a screen
   ends: add the rest as rows of its own just below, and port the first.
2. Read the Swift files of the row as they are on `main` tonight, then write each one's Kotlin
   file of the same name, with the shared components it needs and nothing beyond.
3. Its pages get their `@Preview` and their entry in `DebugPreviews`, its pure logic its unit
   tests (those the Swift side has, at least).
4. The row becomes « Porté », with the iOS commit it was read at, in the same pull request. This
   table is the one file outside `android/` a night may change.
5. Then the iOS commits since `ported-up-to`, oldest first: one on a row « Porté » is ported, unless
   the row was read after it; one on a row « À porter » is left, the row will read it. When all of
   them are settled, `ported-up-to` becomes the commit of `main` the night started from; when one
   could not be, it stops just before that one. On the first night it is the commit of row 0.

One pull request a night: `feat(android): port <row>`. No `NotPortedYet` is left behind in a screen
the row covers, and none is removed for one it does not.

## Once every row is « Porté »

The shared routine alone: each night, the iOS commits since `ported-up-to`.

## Always

- Android only: never `ios/`, `server/`, `shared/`, `scripts/` or `infra/`. What a port asks for
  there goes in the report.
- Nothing is published: there is no Play listing, no upload key and no release workflow. The
  owner decides when.
- Purchases wait for Play Billing on the server: a subscription screen is ported with its fake
  store, and the report says so.
- The report ends with the rows left and the screens the owner has not seen yet.
