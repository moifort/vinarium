package com.polyforms.vinarium.features.scan

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.scan.bottles.BottleToPlace
import com.polyforms.vinarium.features.wines.CompanionPhotoCache
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.features.wines.WineContactPhotos
import com.polyforms.vinarium.features.wines.thumbnails
import com.polyforms.vinarium.shared.AnalyticsEvent
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.jpeg
import com.polyforms.vinarium.shared.reportError
import com.polyforms.vinarium.shared.track
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/** Where a scan opens: the camera, or what was already chosen on the add sheet, which goes straight to the reading. */
sealed interface ScanStart {
    data object Camera : ScanStart
    data class Photo(val jpeg: ByteArray) : ScanStart

    /** A drink named in words, identified without a photo. */
    data class Text(val text: String) : ScanStart
}

/** What a scan ended on. */
enum class ScanOutcome { ADDED_TO_CELLAR, ADDED_TO_FAVORITES, ADDED_TO_RECOMMENDATIONS, ADDED }

sealed interface ScanStep {
    data object Camera : ScanStep
    data object Analyzing : ScanStep

    /** Nothing was recognised on the photo or in the words. */
    data object NoResult : ScanStep

    /** The photo read, null when the drink was named in words. */
    data class Review(val result: ScanResult, val photo: ByteArray?) : ScanStep
    data class Placing(val wine: AddedBottle) : ScanStep

    /** The bottles of a wine case, placed one after another. */
    data class PlacingCase(val bottles: List<BottleToPlace>) : ScanStep
    data class Confirmed(val wine: AddedBottle, val place: BottlePlace) : ScanStep
    data class Finished(val outcome: ScanOutcome) : ScanStep
}

/** One label, or a few words, from the reading to the bottle put away (`ScanViewModel.swift`). */
class ScanViewModel(
    start: ScanStart = ScanStart.Camera,
    /** Typed on the add sheet before the camera opened: it goes with every photo taken in this scanner. */
    private val description: String? = null,
    private val scope: CoroutineScope,
    /** Outlives the page: a bottle being written is written even if the scanner goes. */
    private val writes: CoroutineScope = accountScope,
    private val client: ScanClient = ScanClient.live,
    private val savePortraits: (ScanSubmission, String) -> Unit = ::keepPortraits,
) {
    /** There is no photo to take again: leaving the flow leaves the scanner. */
    val isTextStart = start is ScanStart.Text
    var step by mutableStateOf(if (start == ScanStart.Camera) ScanStep.Camera else ScanStep.Analyzing)
        private set
    var error by mutableStateOf<String?>(null)
        private set

    /** The scan allowance is spent: the offer opens over the camera rather than an error. */
    var isPaywallShown by mutableStateOf(false)
        private set
    var isSaving by mutableStateOf(false)
        private set
    var location by mutableStateOf<TastingPlace?>(null)

    /** What the web search found, while the review page is open. */
    var enrichment by mutableStateOf<BeverageEnrichment?>(null)
        private set

    /** Nothing is left to show: the scanner closes. */
    var isOver by mutableStateOf(false)
        private set
    private var reading: Job? = null

    /** The camera streams on its own step only: once the photo is taken it is closed, and opens again on the way back. */
    val isCameraLive: Boolean get() = step == ScanStep.Camera && !isPaywallShown && !isTextStart

    init {
        when (start) {
            ScanStart.Camera -> Unit
            is ScanStart.Photo -> read(start.jpeg)
            is ScanStart.Text -> analyze(null, start.text) { client.identify(start.text) }
        }
    }

    fun read(jpeg: ByteArray) = analyze(jpeg, description) { client.scan(jpeg, description) }

    private fun analyze(photo: ByteArray?, words: String?, request: suspend () -> ScanResult) {
        reading?.cancel()
        enrichment = null
        error = null
        step = ScanStep.Analyzing
        track(AnalyticsEvent.ScanStarted)
        reading = scope.launch {
            val result = try {
                request()
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (failure: Exception) {
                step = ScanStep.Camera
                if (failure is ApiError.Domain && failure.code == "QUOTA_EXHAUSTED") {
                    // Not a failure: where the plan stops.
                    track(AnalyticsEvent.ScanBlockedByQuota)
                    isPaywallShown = true
                } else error = reportError(failure)
                return@launch
            }
            if (!result.recognized) {
                track(AnalyticsEvent.ScanNoResult)
                step = ScanStep.NoResult
                return@launch
            }
            track(AnalyticsEvent.ScanSucceeded)
            step = ScanStep.Review(result, photo)
            // Words were already looked up on the web.
            if (photo == null || result.hasMarketFields) return@launch
            try {
                enrichment = client.enrich(result, words)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (late: Exception) {
                // The page is complete without it.
            }
        }
    }

    fun submit(submission: ScanSubmission) {
        if (isSaving) return
        reading?.cancel()
        isSaving = true
        error = null
        writes.launch {
            try {
                val wines = client.add(submission)
                // The tasting, the people and their portraits go with the first bottle.
                val first = wines.firstOrNull() ?: throw ApiError.InvalidResponse()
                savePortraits(submission, first.id)
                repeat(wines.size) { track(AnalyticsEvent.BottleAdded(isScanned = true)) }
                step = when {
                    submission.choice == ScanDestination.CELLAR && wines.size > 1 -> ScanStep.PlacingCase(
                        wines.map { BottleToPlace(it.id, 0, Wine.overline(submission.look.domain, it.name), submission.details, submission.look, cases = 1) },
                    )
                    submission.choice == ScanDestination.CELLAR -> ScanStep.Placing(first)
                    submission.isFavorite -> ScanStep.Finished(ScanOutcome.ADDED_TO_FAVORITES)
                    submission.isRecommended -> ScanStep.Finished(ScanOutcome.ADDED_TO_RECOMMENDATIONS)
                    else -> ScanStep.Finished(ScanOutcome.ADDED)
                }
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (failure: Exception) {
                error = reportError(failure)
            } finally {
                isSaving = false
            }
        }
    }

    /** The bottle stands there. Said only to who waits for it: they may have gone back to the camera. */
    fun placed(wine: AddedBottle, place: BottlePlace) {
        if ((step as? ScanStep.Placing)?.wine?.id != wine.id) return
        step = ScanStep.Confirmed(wine, place)
    }

    fun finish(outcome: ScanOutcome) {
        step = ScanStep.Finished(outcome)
    }

    /** Back to the camera with nothing kept, or out of a scanner opened from words. */
    fun reset() {
        reading?.cancel()
        enrichment = null
        location = null
        error = null
        if (isTextStart) isOver = true else step = ScanStep.Camera
    }

    fun dismissError() {
        error = null
        // Words kept the scanner up only to say this.
        if (isTextStart && step == ScanStep.Camera) isOver = true
    }

    fun dismissPaywall() {
        isPaywallShown = false
        if (isTextStart) isOver = true
    }
}

private fun keepPortraits(submission: ScanSubmission, wineID: String) {
    val photos = CompanionPhotoCache()
    if (submission.people != WineContactPhotos()) photos.savePeople(submission.people, wineID)
    if (submission.company.isNotEmpty()) photos.save(submission.company.thumbnails, wineID)
}
