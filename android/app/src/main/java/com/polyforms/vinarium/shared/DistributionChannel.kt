package com.polyforms.vinarium.shared

import android.content.Context
import android.os.Build

/**
 * Where this copy of the app came from, the counterpart of iOS's `DistributionChannel`. Sentry
 * reports only what Google Play installed: a debug build, the e2e and benchmark builds, or a
 * release APK pushed by adb are the developer's, and their noise must not reach the readers'
 * project.
 *
 * Unlike iOS, Android cannot tell a Play testing track from production at runtime: the same
 * bundle is promoted from the internal track, and Play installs both. A tester's copy from
 * Play therefore still reports.
 */
object DistributionChannel {
    const val PLAY_STORE = "com.android.vending"

    /** Whether a build reports to Sentry: a release build, given its DSN, installed by Play. */
    fun reportsToSentry(debug: Boolean, dsn: String, installer: String?): Boolean =
        !debug && dsn.isNotEmpty() && installer == PLAY_STORE

    /** The package that installed this app, or null when the system does not say. */
    fun installerOf(context: Context): String? = runCatching {
        val packageManager = context.packageManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            packageManager.getInstallSourceInfo(context.packageName).installingPackageName
        } else {
            @Suppress("DEPRECATION")
            packageManager.getInstallerPackageName(context.packageName)
        }
    }.getOrNull()
}
