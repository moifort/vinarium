package com.polyforms.vinarium.features.dashboard

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.wines.WinePreview
import com.polyforms.vinarium.shared.AnalyticsEvent
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.appScope
import com.polyforms.vinarium.shared.reportError
import com.polyforms.vinarium.shared.trackOnce
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.serialization.serializer

/**
 * The home's figures and shortlists. It opens on what it showed last time, read from disk before
 * anything is asked of the network, and the first answer replaces it silently instead of behind a
 * loader (`DashboardViewModel.swift`).
 */
class DashboardModel(private val client: DashboardClient = DashboardClient.live) {
    var data by mutableStateOf(cache.read())
        private set
    var loadFailed by mutableStateOf(false)
        private set
    private var generation = 0

    suspend fun load() {
        generation += 1
        val asked = generation
        loadFailed = false
        try {
            val fetched = client.data()
            // A reload asked since carries the newer answer.
            if (asked != generation) return
            data = fetched
            appScope.launch(Dispatchers.IO) { cache.write(fetched) }
            if (fetched.bottleCount >= STOCKED) trackOnce(AnalyticsEvent.CellarStocked(fetched.bottleCount))
        } catch (error: Exception) {
            if (error is CancellationException) throw error
            reportError(error)
            if (asked == generation) loadFailed = true
        }
    }

    fun markFavorite(id: String, isFavorite: Boolean) {
        data = data?.marking(id, isFavorite)
    }

    /** What the home already knows of a wine, for its page's first frame. */
    fun preview(id: String): WinePreview? {
        val home = data ?: return null
        return (home.featured + home.tastings + home.favorites).firstOrNull { it.id == id }?.let(WinePreview::of) ?: home.recent.firstOrNull { it.wineID == id }?.let(WinePreview::of)
    }

    private companion object {
        /** A cellar worth opening the app for: below this the app is a form that was filled in once. */
        const val STOCKED = 10

        /** Bump the version whenever [DashboardData] changes shape. */
        val cache = SnapshotCache("dashboard", 1, DashboardData.serializer())
    }
}
