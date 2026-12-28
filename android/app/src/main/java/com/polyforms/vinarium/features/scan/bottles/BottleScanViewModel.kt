package com.polyforms.vinarium.features.scan.bottles

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.cellar.CellarSelection
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.scan.AddedBottle
import com.polyforms.vinarium.shared.AnalyticsEvent
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.platform.jpeg
import com.polyforms.vinarium.shared.reportError
import com.polyforms.vinarium.shared.track
import kotlinx.coroutines.CancellationException

/**
 * One photo, several bottles: the photo is read, the reader counts, corrects or drops the bottles
 * found, then every one is placed one after another, or left out for later (`BottleScanViewModel.swift`).
 */
class BottleScanViewModel(
    /** The one the scanner was opened from: the placement opens on it, and asks nothing when it keeps no slots. */
    private val cellar: CellarSummary? = null,
    private val client: BottleScanClient = BottleScanClient.live,
    private val storedCellar: () -> String? = CellarSelection::stored,
) {
    enum class Step { CAMERA, DETECTING, /** The photo could not be read; `retry` reads it again. */ UNREAD, NO_RESULT, CHECKLIST, ADDING, PLACING, DONE }

    var step by mutableStateOf(Step.CAMERA)
        private set
    var wines by mutableStateOf(emptyList<DetectedWine>())
        private set
    var kept by mutableStateOf(emptySet<Int>())
        private set

    /** The bottles written, being placed. */
    var placement by mutableStateOf<BottlePlacementViewModel?>(null)
        private set
    var error by mutableStateOf<String?>(null)

    /** Nothing was written; the checklist is as the reader left it. */
    var addFailed by mutableStateOf(false)

    /** The plan does not cover it, or its allowance is spent. */
    var isPaywallShown by mutableStateOf(false)

    /** The last photo taken, to read it again after a failure. */
    private var photo: ByteArray? = null

    suspend fun detect(jpeg: ByteArray) {
        photo = jpeg
        step = Step.DETECTING
        error = null
        val found = try {
            client.detect(jpeg)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            if (step != Step.DETECTING || photo !== jpeg) return
            step = if (refuses(failure)) Step.CAMERA else Step.UNREAD.also { reportError(failure) }
            return
        }
        // The reader left the reading, or took another photo, meanwhile.
        if (step != Step.DETECTING || photo !== jpeg) return
        if (found.isEmpty()) {
            step = Step.NO_RESULT
            return
        }
        wines = found
        kept = found.filter { it.isNamed }.map { it.id }.toSet()
        step = Step.CHECKLIST
    }

    /** Reads the same photo again. */
    suspend fun retry() = photo?.let { detect(it) } ?: retake()

    /** Back to the camera for another photo. */
    fun retake() {
        wines = emptyList()
        kept = emptySet()
        photo = null
        step = Step.CAMERA
    }

    /** Drops a line, or takes it back with the count it had. */
    fun toggle(id: Int) {
        if (wines.none { it.id == id && it.isNamed }) return
        kept = if (id in kept) kept - id else kept + id
    }

    /** Below one bottle, the line is dropped. */
    fun setCount(count: Int, id: Int) {
        if (wines.none { it.id == id && it.isNamed }) return
        if (count <= 0) {
            kept -= id
            return
        }
        wines = wines.map { if (it.id == id) it.counted(minOf(count, MAX_BOTTLES)) else it }
        kept += id
    }

    /** The reader's own words win over the reading; the bottle is kept. */
    fun correct(id: Int, correction: BottleCorrection) {
        val wine = wines.firstOrNull { it.id == id } ?: return
        if (!correction.isValid) return
        // The bottles already in the cellar were those of what the photo read.
        val inCellar = if (correction == BottleCorrection.of(wine.label)) wine.inCellar else 0
        val corrected = wine.copy(label = correction.applied(wine.label), inCellar = inCellar)
        // Named at last: on top, where the reader is looking.
        wines = if (wine.isNamed) wines.map { if (it.id == id) corrected else it } else listOf(corrected) + wines.filter { it.id != id }
        kept += id
    }

    val keptWines: List<DetectedWine> get() = wines.filter { it.id in kept }

    /** A case kept still waits for its number of bottles. */
    val needsCount: Boolean get() = keptWines.any { it.needsCount }
    val keptBottleCount: Int get() = keptWines.sumOf { it.count }

    suspend fun addKept() {
        val sent = keptWines
        if (step != Step.CHECKLIST || sent.isEmpty() || needsCount || keptBottleCount > MAX_BOTTLES) return
        step = Step.ADDING
        error = null
        try {
            val added = client.add(sent)
            repeat(added.size) { track(AnalyticsEvent.BottleAdded(isScanned = true)) }
            startPlacing(toPlace(added, sent))
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            step = Step.CHECKLIST
            if (refuses(failure)) return
            reportError(failure)
            addFailed = true
        }
    }

    private suspend fun startPlacing(bottles: List<BottleToPlace>) {
        val cellarID = if (cellar != null) cellar.placementID else storedCellar()
        val placing = BottlePlacementViewModel(bottles, cellarID, client) { step = Step.DONE }
        placement = placing
        if (cellar?.isOpen == true) placing.placeAll(cellar)
        if (step != Step.DONE) step = if (placing.current == null) Step.DONE else Step.PLACING
    }

    /** Whether the server refused the call for the reader's plan or their day, and says so. */
    private fun refuses(failure: Exception): Boolean {
        when ((failure as? ApiError.Domain)?.code) {
            "PREMIUM_REQUIRED", "QUOTA_EXHAUSTED" -> isPaywallShown = true
            "DAILY_LIMIT_REACHED" -> error = L("Beaucoup de photos lues aujourd'hui. Les suivantes seront lues demain.")
            else -> return false
        }
        return true
    }

    companion object {
        /** The server takes at most this many bottles in one add. */
        const val MAX_BOTTLES = 60

        /** The bottles come back in the order the wines were sent, `count` per wine. */
        private fun toPlace(bottles: List<AddedBottle>, wines: List<DetectedWine>): List<BottleToPlace> {
            val lines = wines.flatMap { wine -> List(wine.count) { wine } }
            // Another count would mean the server split them otherwise: each bottle is then its own line rather than a wrong one.
            if (lines.size != bottles.size) return bottles.mapIndexed { index, bottle -> BottleToPlace.of(bottle, line = -1 - index) }
            return bottles.zip(lines) { bottle, wine -> BottleToPlace.of(bottle, wine) }
        }
    }
}

/** Null is the primary cellar. */
val CellarSummary.placementID: String? get() = if (isPrimary) null else id
