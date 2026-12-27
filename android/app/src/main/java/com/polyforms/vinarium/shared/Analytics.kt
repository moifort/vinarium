package com.polyforms.vinarium.shared

import android.content.Context
import android.os.Bundle
import androidx.compose.material.icons.outlined.Map
import androidx.compose.runtime.key
import com.google.firebase.FirebaseApp
import com.google.firebase.analytics.FirebaseAnalytics
import com.polyforms.vinarium.BuildConfig

/** The milestones of `Analytics.swift`, under the same names: both apps feed one funnel. */
sealed class AnalyticsEvent(val name: String, val parameters: Map<String, Any> = emptyMap()) {
    data object OnboardingStarted : AnalyticsEvent("onboarding_started")

    class OnboardingCompleted(rows: Int, cols: Int, fromPreset: Boolean) : AnalyticsEvent(
        "onboarding_completed",
        mapOf("rows" to rows, "cols" to cols, "capacity" to rows * cols, "from_preset" to fromPreset),
    )

    /** A bottle entered the cellar, read by a scan or typed. */
    class BottleAdded(isScanned: Boolean) : AnalyticsEvent("bottle_added", mapOf("source" to if (isScanned) "scan" else "manual"))
    data object ScanStarted : AnalyticsEvent("scan_started")
    data object ScanSucceeded : AnalyticsEvent("scan_succeeded")
    data object ScanNoResult : AnalyticsEvent("scan_no_result")
    data object ScanBlockedByQuota : AnalyticsEvent("scan_blocked_quota")

    /** The cellar became worth opening the app for: once per install. */
    class CellarStocked(bottles: Int) : AnalyticsEvent("cellar_stocked", mapOf("bottles" to bottles))
    class PaywallShown(trigger: String) : AnalyticsEvent("paywall_shown", mapOf("trigger" to trigger))
}

/** Off in debug: an emulator must not count as an install. The SDK reports its own events too. */
fun startAnalytics() {
    analytics()?.setAnalyticsCollectionEnabled(!BuildConfig.DEBUG)
}

/** Records a milestone. Nothing to handle for a screen, whatever happens. */
fun track(event: AnalyticsEvent) {
    if (BuildConfig.DEBUG) return
    val parameters = Bundle()
    event.parameters.forEach { (key, value) ->
        when (value) {
            is Int -> parameters.putLong(key, value.toLong())
            is Boolean -> parameters.putLong(key, if (value) 1 else 0)
            else -> parameters.putString(key, value.toString())
        }
    }
    analytics()?.logEvent(event.name, parameters)
}

/** Fired at most once per install, whatever the caller does. */
fun trackOnce(event: AnalyticsEvent) {
    val store = AppContext.get().getSharedPreferences("analytics", Context.MODE_PRIVATE)
    if (store.getBoolean(event.name, false)) return
    store.edit().putBoolean(event.name, true).apply()
    track(event)
}

private fun analytics(): FirebaseAnalytics? =
    if (FirebaseApp.getApps(AppContext.get()).isEmpty()) null else FirebaseAnalytics.getInstance(AppContext.get())
