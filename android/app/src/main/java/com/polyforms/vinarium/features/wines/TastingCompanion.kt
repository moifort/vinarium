package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.outlined.Map
import java.util.Base64
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString

/** A small portrait kept on this phone, as JPEG bytes written in base 64: comparable, and storable in a snapshot. */
@Serializable
@JvmInline
value class Thumbnail(val base64: String) {
    val bytes: ByteArray get() = Base64.getDecoder().decode(base64)

    companion object {
        fun of(bytes: ByteArray) = Thumbnail(Base64.getEncoder().encodeToString(bytes))
    }
}

/**
 * Only the name is part of the shared tasting record. The optional thumbnail stays with the draft
 * until the person saves that record.
 */
@Serializable
data class TastingCompanion(val name: String, val thumbnail: Thumbnail? = null) {
    val initials: String
        get() {
            val words = name.split(Regex("\\s+")).filter(String::isNotEmpty)
            return ((words.firstOrNull()?.take(1) ?: "") + (if (words.size > 1) words.last().take(1) else "")).uppercase()
        }
}

/**
 * The server stores one entry per name. Picking an existing entry again replaces its portrait,
 * including a contact typed by hand the first time.
 */
fun List<TastingCompanion>.selecting(person: TastingCompanion): List<TastingCompanion> =
    if (any { it.name == person.name }) map { if (it.name == person.name) person else it } else this + person

/** Tapping a shortcut adds the person, tapping it again takes them away. */
fun List<TastingCompanion>.toggling(person: TastingCompanion): List<TastingCompanion> =
    if (any { it.name == person.name }) filter { it.name != person.name } else this + person

val List<TastingCompanion>.names: List<String> get() = map { it.name }
val List<TastingCompanion>.thumbnails: Map<String, Thumbnail> get() = mapNotNull { person -> person.thumbnail?.let { person.name to it } }.toMap()
val List<TastingCompanion>.firstNames: String get() = names.joinToString(", ") { it.trim().split(Regex("\\s+")).first() }

/**
 * The portraits kept with one bottle, beside those of the tasting. A giver and a recommender are kept
 * apart even under one name: replacing one leaves the other.
 */
@Serializable
data class WineContactPhotos(val giver: TastingCompanion? = null, val recommender: TastingCompanion? = null) {
    fun matching(giver: String?, recommender: String?) = WineContactPhotos(
        this.giver?.takeIf { it.name == giver && it.thumbnail != null },
        this.recommender?.takeIf { it.name == recommender && it.thumbnail != null },
    )
}
