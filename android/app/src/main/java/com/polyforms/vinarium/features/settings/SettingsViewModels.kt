package com.polyforms.vinarium.features.settings

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.unit.coerceAtMost
import com.polyforms.vinarium.features.cellar.CellarClient
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.onboarding.OnboardingLimits
import com.polyforms.vinarium.features.onboarding.PresetChoice
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Strings
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.supervisorScope
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.tasks.await

/** Runs `operation`; what it failed with, reported and said to the person, or null. */
internal suspend fun failureOf(operation: suspend () -> Unit): String? = try {
    operation()
    null
} catch (cancelled: CancellationException) {
    throw cancelled
} catch (failure: Exception) {
    reportError(failure)
}

/** The counts under the rows, handed on to the pages behind them so they open at once. */
class SettingsHomeViewModel(
    private val cellarClient: CellarClient = CellarClient.live,
    private val client: HouseholdClient = HouseholdClient.live,
) {
    var cellars by mutableStateOf<List<CellarSummary>?>(null)
        private set
    var sharing by mutableStateOf<SharingSummary?>(null)
        private set

    /** Side by side; a failure keeps the previous value, the pages behind the rows say their own. */
    suspend fun load() = supervisorScope {
        val cellars = async { runCatching { cellarClient.cellars() } }
        val sharing = async { runCatching { client.sharing() } }
        cellars.await().onSuccess { this@SettingsHomeViewModel.cellars = it }
        sharing.await().onSuccess { this@SettingsHomeViewModel.sharing = it }
    }
}

class ProfileSettingsViewModel(
    firstName: String?,
    private val signOut: suspend () -> Unit,
    private val client: SettingsClient = SettingsClient.live,
) {
    var firstName by mutableStateOf(firstName)
        private set
    var isLoading by mutableStateOf(firstName == null)
        private set
    var loadError by mutableStateOf<String?>(null)
        private set
    var isDeleting by mutableStateOf(false)
        private set
    var deleteError by mutableStateOf<String?>(null)
        private set

    suspend fun load() {
        if (firstName != null) return
        loadError = failureOf { firstName = client.firstName() }
        isLoading = false
    }

    /** The server erases the account and its Firebase user; the session left behind is then dropped. */
    suspend fun deleteAccount() {
        if (isDeleting) return
        isDeleting = true
        deleteError = null
        try {
            deleteError = failureOf {
                client.deleteAccount()
                signOut()
            }
        } finally {
            isDeleting = false
        }
    }
}

class ChangelogViewModel(private val client: SettingsClient = SettingsClient.live) {
    var entries by mutableStateOf(cache[Strings.appLanguage])
        private set

    /** The first read is over: an empty page then means there is nothing, or no network. */
    var isLoaded by mutableStateOf(entries != null)
        private set

    suspend fun load() {
        val language = Strings.appLanguage
        failureOf {
            val read = client.changelog()
            cache[language] = read
            entries = read
        }
        isLoaded = true
    }

    private companion object {
        /** Read once a launch, by language: the server writes the notes in the reader's. */
        val cache = mutableMapOf<String, List<ChangelogVersion>>()
    }
}

class CellarsSettingsViewModel(initial: List<CellarSummary>?, private val client: CellarClient = CellarClient.live) {
    var cellars by mutableStateOf(initial)
        private set
    var error by mutableStateOf<String?>(null)
        private set

    fun add(cellar: CellarSummary) {
        cellars = cellars.orEmpty() + cellar
    }

    /** A failed refresh keeps the list already there. */
    suspend fun load() {
        val message = failureOf { cellars = client.cellars() }
        error = message.takeIf { cellars == null }
    }
}

/** One cellar: its name, its grid; renamed by leaving the field or the page, deleted once empty. */
class CellarSettingsViewModel(cellar: CellarSummary, private val client: CellarClient = CellarClient.live) {
    var cellar by mutableStateOf(cellar)
        private set
    var name by mutableStateOf(cellar.name.orEmpty())
    var error by mutableStateOf<String?>(null)
    var isDeleted by mutableStateOf(false)
        private set
    var isDeleting by mutableStateOf(false)
        private set
    private val renaming = Mutex()

    /** Saves the name when it changed; true once the server has it. */
    suspend fun rename(): Boolean = renaming.withLock {
        // One at a time: the last name typed is the one the server keeps.
        val wanted = name.trim()
        if (isDeleted || isDeleting || wanted.isEmpty() || wanted == cellar.name) return false
        error = failureOf {
            val renamed = client.rename(cellar.id, wanted)
            cellar = cellar.copy(name = renamed.name)
        }
        error == null
    }

    suspend fun delete(): Boolean {
        if (isDeleted || isDeleting) return false
        isDeleting = true
        try {
            error = failureOf {
                client.delete(cellar.id)
                isDeleted = true
            }
        } finally {
            isDeleting = false
        }
        return isDeleted
    }

    fun resized(info: CellarSettingsInfo) {
        cellar = cellar.copy(
            rows = info.rows,
            cols = info.cols,
            zones = info.zones,
            capacity = info.capacity,
            placedCount = info.placedCount,
        )
    }
}

/** The onboarding's cooler then dimensions, from the cellar's current size; the server refuses to strand bottles. */
class CellarReconfigureViewModel(
    cellar: CellarSummary,
    private val client: SettingsClient = SettingsClient.live,
) {
    enum class Step { PRESET, DIMENSIONS }

    private val cellarId = cellar.id
    var step by mutableStateOf(Step.PRESET)
    var rows by mutableIntStateOf(cellar.rows.coerceIn(1, OnboardingLimits.MAX_ROWS))
    var cols by mutableIntStateOf(cellar.cols.coerceIn(1, OnboardingLimits.MAX_COLS))
    var zones by mutableIntStateOf(cellar.zones.coerceIn(1, OnboardingLimits.MAX_ZONES))
    var isSubmitting by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)

    /** How many bottles stand outside the grid asked for, once refused. */
    var blockedCount by mutableStateOf<Int?>(null)

    val blockedMessage: String
        get() {
            val count = blockedCount ?: 0
            val bottles = if (count == 1) L("1 bouteille est placée") else L("%lld bouteilles sont placées", count)
            return L("%@ au-delà des nouvelles dimensions. Déplacez-les ou retirez-les d'abord.", bottles)
        }

    fun select(choice: PresetChoice) {
        if (choice is PresetChoice.Preset) {
            val grid = choice.preset.defaultGrid()
            rows = grid.rows
            cols = grid.cols
            zones = choice.preset.zones.coerceAtMost(OnboardingLimits.MAX_ZONES)
        }
        step = Step.DIMENSIONS
    }

    /** The new grid once saved; null when refused or failed, and the screen says why. */
    suspend fun submit(): CellarSettingsInfo? {
        if (isSubmitting) return null
        isSubmitting = true
        blockedCount = null
        var saved: CellarSettingsInfo? = null
        try {
            error = failureOf {
                when (val outcome = client.reconfigure(rows, cols, zones, cellarId)) {
                    is ReconfigureOutcome.Success -> saved = outcome.info
                    is ReconfigureOutcome.Blocked -> blockedCount = outcome.outOfBounds
                }
            }
        } finally {
            // Saved, the screen is on its way out: a second tap must not save again.
            isSubmitting = saved != null
        }
        return saved
    }
}

/** The account out to a JSON file, and back in from one. */
class ImportExportViewModel(private val client: SettingsClient = SettingsClient.live) {
    var isWorking by mutableStateOf(false)
        private set
    var status by mutableStateOf<String?>(null)
        private set
    var error by mutableStateOf<String?>(null)
        private set
    private var payload: String? = null

    private suspend fun work(operation: suspend () -> Unit) {
        if (isWorking) return
        isWorking = true
        status = null
        error = null
        try {
            error = failureOf(operation)
        } finally {
            isWorking = false
        }
    }

    /** Reads the account before the file is asked for; true once there is something to write. */
    suspend fun prepareExport(): Boolean {
        var isReady = false
        work {
            payload = null
            payload = client.exportData()
            isReady = true
        }
        return isReady
    }

    /** No file was chosen: the account does not stay in memory. */
    fun cancelExport() {
        payload = null
    }

    suspend fun finishExport(write: suspend (String) -> Unit) = work {
        write(payload ?: error(L("Une erreur est survenue")))
        payload = null
        status = L("Export terminé.")
    }

    /** `read` gives null for a file larger than any export. */
    suspend fun import(read: suspend () -> ByteArray?) {
        var isUnreadable = false
        work {
            val text = try {
                read()?.decodeToString(throwOnInvalidSequence = true)
            } catch (_: CharacterCodingException) {
                null
            }
            // The file's fault, not the app's: said, never reported.
            if (text == null) isUnreadable = true
            else status = L("Import terminé : %lld éléments restaurés.", client.importData(text))
        }
        if (isUnreadable) error = L("Fichier illisible.")
    }
}
