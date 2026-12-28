package com.polyforms.vinarium.features.wines

import androidx.compose.ui.semantics.role
import com.polyforms.vinarium.shared.Moment
import com.polyforms.vinarium.shared.folded
import java.text.Collator
import java.time.Instant
import kotlin.math.max
import kotlinx.serialization.Serializable

/** What a person did around a bottle. Each field that asks for a name asks for one of these. */
enum class PersonRole { GIVER, RECIPIENT, RECOMMENDER, COMPANION }

/** Someone already named on a bottle, offered as a shortcut wherever a person is asked. */
@Serializable
data class KnownPerson(
    val name: String,
    val gave: Int = 0,
    val received: Int = 0,
    val recommended: Int = 0,
    val tasted: Int = 0,
    /** When this phone last chose them. The server only knows how many bottles name them. */
    val lastChosen: Moment? = null,
    /** Never leaves this phone. */
    val thumbnail: Thumbnail? = null,
) {
    val companion: TastingCompanion get() = TastingCompanion(name, thumbnail)
    private val total: Int get() = gave + received + recommended + tasted

    fun bottles(role: PersonRole): Int = when (role) {
        PersonRole.GIVER -> gave
        PersonRole.RECIPIENT -> received
        PersonRole.RECOMMENDER -> recommended
        PersonRole.COMPANION -> tasted
    }

    fun chosen(role: PersonRole, at: Instant): KnownPerson = when (role) {
        PersonRole.GIVER -> copy(gave = max(gave, 1), lastChosen = at)
        PersonRole.RECIPIENT -> copy(received = max(received, 1), lastChosen = at)
        PersonRole.RECOMMENDER -> copy(recommended = max(recommended, 1), lastChosen = at)
        PersonRole.COMPANION -> copy(tasted = max(tasted, 1), lastChosen = at)
    }

    companion object {
        /** Whoever already played this part, the last chosen first, then the most named. */
        fun order(role: PersonRole): Comparator<KnownPerson> =
            compareByDescending<KnownPerson> { it.bottles(role) > 0 }.thenByDescending { it.lastChosen ?: Instant.MIN }
                .thenByDescending { it.bottles(role) }.thenByDescending { it.total }.thenBy(Collator.getInstance()) { it.name }
    }
}

/** The order a field opens on: whoever it already names, then the likeliest. */
fun List<KnownPerson>.suggested(role: PersonRole, chosen: List<String>): List<String> {
    val sorted = sortedWith(KnownPerson.order(role)).map { it.name }
    return sorted.filter { it in chosen } + sorted.filter { it !in chosen }
}

/** The names a text looks for: all of them for nothing or for one of them in full. */
fun List<String>.narrowed(typed: String): List<String> = if (typed.isEmpty() || typed in this) this else filter { matchesName(it, typed) }

/** Every word typed starts a word of this name, whatever the accents and the case: "cle" finds "Jean-Clément Roy". */
fun matchesName(name: String, typed: String): Boolean {
    fun words(text: String) = folded(text).split(Regex("[^\\p{L}\\p{N}]+")).filter(String::isNotEmpty)
    val own = words(name)
    return words(typed).all { start -> own.any { it.startsWith(start) } }
}
