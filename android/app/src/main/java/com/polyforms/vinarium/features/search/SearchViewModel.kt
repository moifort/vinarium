package com.polyforms.vinarium.features.search

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** The search as it is typed: it waits for a pause, and only the last question's answer shows (`SearchViewModel.swift`). */
class SearchViewModel(private val scope: CoroutineScope, private val client: SearchClient = SearchClient.live) {
    var query by mutableStateOf("")
        private set
    var filters by mutableStateOf(SearchFilters())
        private set
    var results by mutableStateOf(SearchResults())
        private set
    var isLoading by mutableStateOf(false)
        private set
    var hasFailed by mutableStateOf(false)
        private set
    private var searching: Job? = null

    /** Nothing is searched without text nor filter: the page then says what can be looked for. */
    val hasActiveSearch: Boolean get() = query.isNotBlank() || filters.isActive

    fun type(text: String) {
        if (text == query) return
        query = text
        search()
    }

    fun turn(to: SearchFilters) {
        if (to == filters) return
        filters = to
        search()
    }

    /** Asks again, after a pause that a next keystroke starts over; also once a wine opened from here has changed. */
    fun search() {
        searching?.cancel()
        hasFailed = false
        isLoading = hasActiveSearch
        if (!hasActiveSearch) {
            results = SearchResults()
            return
        }
        searching = scope.launch {
            delay(PAUSE)
            try {
                results = client.search(query, filters)
            } catch (error: Exception) {
                if (error is CancellationException) throw error
                reportError(error)
                hasFailed = true
            }
            isLoading = false
        }
    }

    companion object {
        const val PAUSE = 300L
    }
}
