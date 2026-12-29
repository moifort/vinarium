/**
 * Oldest iOS build the currently deployed GraphQL schema still supports.
 *
 * The build number is `CFBundleVersion`, set by CI to `git rev-list --count HEAD`
 * at tag time, so it grows monotonically with every commit. Builds below this
 * floor are shown a blocking "update required" screen by the app (see
 * `GET /app-config` and `AppSupportGate.swift`).
 *
 * Bump it ONLY when removing a deprecated schema element, to the first build that
 * no longer asks for it, and never above the build on sale: users would be blocked
 * with no update to install. See docs/api-evolution.md for the full runbook.
 */
export const MINIMUM_SUPPORTED_IOS_BUILD = 1

/** Direct App Store link (unlisted distribution), opened by the update screen. */
export const APP_STORE_URL = 'https://apps.apple.com/app/id6789688303'

/** The same floor for the Android app, compared with its `versionCode`. */
export const MINIMUM_SUPPORTED_ANDROID_BUILD = 1

export const PLAY_STORE_URL =
  'https://play.google.com/store/apps/details?id=com.polyforms.vinarium.app'
