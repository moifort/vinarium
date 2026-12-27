package com.polyforms.vinarium.features.wines

import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.role
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.reportError
import java.time.Instant
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * The people already named on a bottle, one tap away wherever the app asks for one
 * (`KnownPeople.swift`). The list opens on what the phone kept. The server is asked once a field shows
 * it, and again only after something changed. A person is their exact name, so a portrait picked once
 * follows that name to the next bottle, on this phone only.
 */
class KnownPeople(private val fetch: suspend () -> List<KnownPerson> = { WineClient.live.people() }) {
    var people by mutableStateOf<List<KnownPerson>>(emptyList())
        private set
    private var userID: String? = null
    private var isStale = true

    /** Nothing was kept yet: the first answer also picks up the portraits of past bottles. */
    private var needsPortraits = true
    private var refreshing: Job? = null

    /** One write at a time, so the last list kept is the last one shown. */
    @OptIn(ExperimentalCoroutinesApi::class)
    private val disk = Dispatchers.IO.limitedParallelism(1)

    /** Follows the session: an account opens on what this phone kept for it, and none leaves nothing behind. */
    fun open(userID: String?) {
        if (this.userID == userID) return
        refreshing?.cancel()
        refreshing = null
        this.userID = userID
        isStale = true
        val kept = userID?.let { CompanionPhotoCache(it).readKnownPeople() }
        needsPortraits = kept == null
        people = kept.orEmpty()
    }

    /** A bottle changed: the next field asks the server again. */
    fun markStale() {
        isStale = true
    }

    /**
     * Asks the server when the list may be behind. The request outlives the sheet that wanted it, and a
     * failure keeps the people already there.
     */
    fun refresh() {
        val account = userID ?: return
        if (!isStale || refreshing?.isActive == true) return
        isStale = false
        refreshing = accountScope.launch {
            val start = Instant.now()
            try {
                val fetched = fetch()
                val portraits = if (needsPortraits) withContext(Dispatchers.IO) { CompanionPhotoCache.portraitsByName() } else emptyMap()
                if (userID == account) adopt(fetched, portraits, start)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (failure: Exception) {
                isStale = true
                reportError(failure)
            }
        }
    }

    /** Puts the people just chosen first, without waiting for the server. */
    fun remember(chosen: List<TastingCompanion>, role: PersonRole) {
        if (chosen.isEmpty()) return
        val now = Instant.now()
        people = chosen.fold(people) { list, person ->
            val known = list.firstOrNull { it.name == person.name } ?: KnownPerson(person.name)
            val fresh = known.chosen(role, now).copy(thumbnail = person.thumbnail ?: known.thumbnail)
            if (known in list) list.map { if (it.name == person.name) fresh else it } else list + fresh
        }
        keep()
    }

    /** Someone picked without a portrait takes the one already known under their name. */
    fun completed(person: TastingCompanion): TastingCompanion = person.copy(thumbnail = person.thumbnail ?: portrait(person.name))

    /** The portrait of exactly this name. */
    fun portrait(name: String): Thumbnail? = people.firstOrNull { it.name == name }?.thumbnail

    /**
     * The server's names, with what only this phone knows about them. Someone chosen since the request
     * left is not in its answer yet, and stays.
     */
    private fun adopt(fetched: List<KnownPerson>, portraits: Map<String, Thumbnail>, since: Instant) {
        needsPortraits = false
        val known = people.associateBy { it.name }
        val names = fetched.map { it.name }.toSet()
        people = fetched.map { it.copy(lastChosen = known[it.name]?.lastChosen, thumbnail = known[it.name]?.thumbnail ?: portraits[it.name]) } +
            people.filter { it.name !in names && (it.lastChosen ?: Instant.MIN) >= since }
        keep()
    }

    private fun keep() {
        val (account, list) = (userID ?: return) to people
        accountScope.launch(disk) { CompanionPhotoCache(account).saveKnownPeople(list) }
    }

    companion object {
        val shared = KnownPeople()

        /** A cellar where a few friends were already named, without an account or a server. */
        fun preview() = KnownPeople { previews }.apply { people = previews }

        val previews = listOf(
            KnownPerson("Jean-Claude Mottet", gave = 3, tasted = 1), KnownPerson("Sophie Bernard", gave = 2, received = 1),
            KnownPerson("Paul Durand", gave = 1, received = 2), KnownPerson("Camille Roy", tasted = 6), KnownPerson("Julien Blanc", tasted = 4),
            KnownPerson("Léa Martin", tasted = 2), KnownPerson("Marc Lefèvre", recommended = 2),
        )
    }
}

/** Null where nobody is known: a preview, a screen outside an account. */
val LocalKnownPeople = compositionLocalOf<KnownPeople?> { null }
