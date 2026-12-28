package com.polyforms.vinarium.shared.vineyard

import androidx.compose.material.icons.outlined.Map
import androidx.compose.runtime.key
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.bottle.ArtworkFiles
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.folded
import java.util.Locale
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.Json

/**
 * The photographs of vineyards shipped with the app, one per wine region, and the rule that picks
 * one from what a wine says of its origin (`VineyardAtlas.swift`): the appellation first, then the
 * region, each by its whole name, then without the mentions a label adds, then by the most specific
 * place it names. The country, when given, must agree; nothing found gives the neutral vineyard.
 */
class VineyardAtlas private constructor(catalogue: Catalogue) {
    @Serializable
    data class Entry(
        val id: String,
        /** ISO 3166 code, "XX" for the neutral vineyard. */
        val country: String,
        val aliases: List<String>,
        val file: String,
        /** The colour at the top of the picture, carried on above it. */
        val sky: String,
        /** The ground the picture fades into. */
        val ground: String,
    ) {
        val photo: BeverageArtwork.Landscape get() = BeverageArtwork.Landscape(file, sky, ground)
    }

    @Serializable
    private data class Catalogue(val fallback: String, val assets: List<Entry>)

    val entries: List<Entry> = catalogue.assets
    val neutral = catalogue.assets.first { it.id == catalogue.fallback }
    private val exact: Map<String, Entry> = buildMap {
        for (entry in catalogue.assets) for (alias in entry.aliases) folded(alias).ifEmpty { null }?.let { putIfAbsent(it, entry) }
    }

    /** The names a longer text may contain, the longest first; four letters at least, so a short one never matches by chance. */
    private val contained = exact.entries.filter { it.key.length >= 4 }.sortedWith(compareBy({ -it.key.length }, { it.key }))
    private val countries = countryNames(catalogue.assets.map { it.country }.toSet() - "XX")

    fun landscape(country: String?, appellation: String?, region: String?): Entry {
        val code = if (country == null || folded(country).isEmpty()) null else countries[folded(country)] ?: return neutral
        for (field in listOf(appellation, region)) {
            val entry = field?.let(::place) ?: continue
            return if (code != null && entry.country != code) neutral else entry
        }
        return neutral
    }

    /** The ISO code of a country as a label writes it, among those the atlas knows. */
    fun countryCode(name: String): String? = countries[folded(name)]

    /** The entry a free text names, if any. */
    fun place(text: String): Entry? {
        val whole = folded(text)
        if (whole.isEmpty()) return null
        exact[whole]?.let { return it }
        val bare = withoutMentions(whole)
        exact[bare]?.let { return it }
        val padded = " $bare "
        // Scripts written without spaces between words are read as a run of characters.
        return contained.firstOrNull { (name, _) -> if (name.any(::isUnspaced)) name in bare else " $name " in padded }?.value
    }

    companion object {
        val shipped: VineyardAtlas? by lazy { ArtworkFiles.text("landscapes.json")?.let { runCatching { of(it) }.getOrNull() } }

        fun of(json: String) = VineyardAtlas(Json { ignoreUnknownKeys = true }.decodeFromString<Catalogue>(json))

        /** Wine uses its origin; other drinks use the same key as their bottle. */
        fun photo(type: BeverageType, subtype: BeverageSubtype?, country: String?, appellation: String?, region: String?): BeverageArtwork.Landscape? =
            if (type == BeverageType.WINE) shipped?.landscape(country, appellation, region)?.photo
            else BeverageArtwork.shipped?.landscapes?.get(BeverageArtwork.key(type, subtype))

        /** The mentions a label adds before or after the place's name. */
        private val mentions = listOf(
            "appellation d origine controlee", "appellation d origine protegee", "appellation controlee", "appellation",
            "denominacion de origen calificada", "denominacion de origen", "denominazione di origine controllata e garantita",
            "denominazione di origine controllata", "denominacao de origem controlada", "indication geographique protegee",
            "grand cru classe", "premier grand cru classe", "cru classe", "cru bourgeois", "grand cru", "premier cru", "1er cru",
            "gran reserva", "reserva", "riserva", "crianza", "superiore", "villages", "aoc", "aop", "igp", "vdp", "docg", "doc", "doca",
            "dop", "do", "dac", "pdo", "pgi", "ava", "qba", "vqa", "wo", "gi", "dao",
        ).sortedByDescending { it.length }

        private fun withoutMentions(folded: String): String {
            var text = folded
            do {
                val before = text
                for (mention in mentions) text = text.removePrefix("$mention ").removeSuffix(" $mention")
            } while (text != before)
            return text
        }

        private fun isUnspaced(char: Char) =
            char.code in 0x3040..0x30FF || char.code in 0x3400..0x4DBF || char.code in 0x4E00..0x9FFF || char.code in 0xF900..0xFAFF

        /** The languages a country may be written in on a label or by the scan. */
        private val languages = listOf(
            "en", "fr", "de", "es", "it", "ja", "pt", "nl", "ca", "eu", "gl", "hu", "el", "ka", "hy", "cs", "sk", "sl", "hr", "sr", "ro",
            "bg", "he", "ar", "tr", "pl", "sv", "da", "nb", "fi", "uk", "ru", "af", "zh", "ko", "hi",
        ).map(Locale::forLanguageTag)

        /** Names the locales do not give: common short forms and three-letter codes. */
        private val otherNames = mapOf(
            "usa" to "US", "u s a" to "US", "u s" to "US", "united states of america" to "US", "america" to "US",
            "etats unis d amerique" to "US", "アメリカ" to "US", "米国" to "US", "美国" to "US",
            "uk" to "GB", "england" to "GB", "angleterre" to "GB", "great britain" to "GB", "grande bretagne" to "GB",
            "イギリス" to "GB", "英国" to "GB", "deutschland" to "DE", "rsa" to "ZA",
            "fra" to "FR", "ita" to "IT", "esp" to "ES", "prt" to "PT", "deu" to "DE", "aut" to "AT", "che" to "CH", "arg" to "AR",
            "chl" to "CL", "aus" to "AU", "nzl" to "NZ", "zaf" to "ZA", "can" to "CA", "hun" to "HU", "grc" to "GR", "geo" to "GE",
            "arm" to "AM", "isr" to "IL", "lbn" to "LB", "jpn" to "JP", "chn" to "CN", "ind" to "IN", "mex" to "MX", "bra" to "BR",
            "ury" to "UY", "rou" to "RO", "mda" to "MD", "svn" to "SI", "hrv" to "HR", "tur" to "TR", "mar" to "MA", "gbr" to "GB",
        )

        private fun countryNames(codes: Set<String>): Map<String, String> = buildMap {
            for (code in codes) {
                put(folded(code), code)
                val place = Locale.Builder().setRegion(code).build()
                for (language in languages) folded(place.getDisplayCountry(language)).ifEmpty { null }?.let { putIfAbsent(it, code) }
            }
            for ((name, code) in otherNames) if (code in codes) put(folded(name), code)
        }
    }
}
