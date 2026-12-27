package com.polyforms.vinarium.shared

import android.os.Bundle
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

private fun analytics(): FirebaseAnalytics? =
    if (FirebaseApp.getApps(AppContext.get()).isEmpty()) null else FirebaseAnalytics.getInstance(AppContext.get())
