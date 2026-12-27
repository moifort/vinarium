package com.polyforms.vinarium.shared

import androidx.compose.foundation.layout.size
import java.text.Normalizer
import java.util.Locale
import kotlinx.coroutines.flow.map

/** The short forms of a place, for a tile too narrow for a full address. */
object PlaceLabel {
    /**
     * "38 Rue de Bellefond, 75009 Paris, France" gives "38 Rue de Bellefond", "Margaux, France"
     * gives "Margaux". A street number set apart by a comma stays with its street.
     */
    fun short(name: String): String = split(name)?.first ?: name

    /** The city of an address, without its postcode, state or country; null when there is none. */
    fun city(name: String): String? {
        val rest = split(name)?.second ?: return null
        return (if (rest.lastOrNull()?.let(::isCountry) == true) rest.dropLast(1) else rest)
            .asReversed().firstNotNullOfOrNull { withoutCodes(it).ifEmpty { null } }
    }

    private fun split(name: String): Pair<String, List<String>>? {
        val parts = name.split(",").map(String::trim).filter(String::isNotEmpty)
        val first = parts.firstOrNull() ?: return null
        val isStreetNumber = first[0].isDigit() && first.length <= 6 && ' ' !in first
        return if (isStreetNumber && parts.size > 1) "$first, ${parts[1]}" to parts.drop(2) else first to parts.drop(1)
    }

    /** Drops postcodes ("75009", "SW1A 1AA") and state or province codes ("CA", "RM"). */
    private fun withoutCodes(part: String): String = part.split(" ")
        .filterNot { word -> word.any(Char::isDigit) || (word.length <= 3 && word.all(Char::isUpperCase)) }
        .joinToString(" ")

    private fun isCountry(part: String): Boolean {
        val name = folded(part)
        return listOf(Locale.getDefault(), Locale.ENGLISH, Locale.forLanguageTag(Strings.appLanguage)).distinct().any { locale ->
            Locale.getISOCountries().any { folded(Locale.Builder().setRegion(it).build().getDisplayCountry(locale)) == name }
        }
    }
}

private val marks = Regex("\\p{M}+")

/** Lower case, without accents, every run of what is neither a letter nor a digit one space: "L’Étoile" and "l etoile" are one name. */
fun folded(text: String): String = Normalizer.normalize(text, Normalizer.Form.NFKD).replace(marks, "").lowercase(Locale.ROOT)
    .map { if (it.isLetterOrDigit()) it else ' ' }.joinToString("").split(' ').filter(String::isNotEmpty).joinToString(" ")

/** `localizedStandardContains`: case and accents aside. */
fun String.containsFolded(other: String): Boolean = plain(this).contains(plain(other))

private fun plain(text: String) = Normalizer.normalize(text, Normalizer.Form.NFKD).replace(marks, "").lowercase(Locale.ROOT)
