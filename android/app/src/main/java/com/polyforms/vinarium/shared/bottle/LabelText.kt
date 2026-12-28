package com.polyforms.vinarium.shared.bottle

import java.text.Normalizer

/** `localizedStandardContains`: blind to case and accents. */
internal fun String.holds(other: String): Boolean = folded().contains(other.folded())

internal fun String.folded(): String =
    Normalizer.normalize(this, Normalizer.Form.NFD).replace(marks, "").lowercase()

private val marks = Regex("\\p{Mn}+")
private val punctuation = Regex("^\\p{P}+|\\p{P}+$")

/** What is written on the label, as the wine gives it. */
data class LabelText(
    val producer: String?,
    val name: String,
    val vintage: Int?,
    val appellation: String?,
    val classification: String?,
    /** The kind of a spirit or other drink ("Whisky", "Bière"), in its title. */
    val kind: String?,
) {
    /**
     * The name, then shorter ones to try in turn when the paper cannot hold it: without the
     * classification, then without the appellation either (`LabelTitle.swift`).
     */
    val titles: List<String>
        get() {
            val unclassified = without(name, classification, producer)
            // The appellation first: it can hold the classification ("Chassagne-Montrachet 1er Cru").
            val bare = without(without(name, appellation, producer), classification, producer)
            return listOf(name, unclassified, bare).distinct()
        }

    /** The same text under a name short enough for a label drawn in the style of its region. */
    val shortened: LabelText
        get() = titles.let { titles -> copy(name = titles.firstOrNull { it.length <= 32 } ?: titles.last()) }

    /** The way a château's label sets its name: "CHÂTEAU" over "Talbot", or the producer over the cuvée. */
    val chateauTitle: Pair<String?, String>
        get() {
            if (producer != null) return producer to name
            val prefix = listOf("Château ", "Chateau ", "Castello ", "Castillo ")
                .firstOrNull { name.startsWith(it, ignoreCase = true) && name.length > it.length } ?: return null to name
            return name.take(prefix.length - 1) to name.drop(prefix.length)
        }

    companion object {
        /**
         * "Château La Tour Blanche" is an estate and its name, which a label often sets apart.
         * "Clos" and "Mas" stay: they are the name.
         */
        fun estate(title: String): Pair<String, String>? {
            val words = title.trim().split(" ", limit = 2)
            if (words.size != 2 || key(words[0]) !in estates || key(words[1]) in generic) return null
            return words[0] to words[1]
        }

        private val estates = setOf(
            "chateau", "domaine", "maison", "bodega", "bodegas", "castello", "tenuta", "weingut", "quinta", "schloss",
        )

        /** Words that name no wine by themselves. */
        private val generic = setOf(
            "", "chateau", "domaine", "clos", "mas", "maison", "cave", "de", "du", "des", "la", "le", "les", "et", "en",
            "vieilles", "vignes", "cuvee", "reserve", "grand", "vin", "rouge", "blanc", "rose", "brut",
        )

        private fun words(text: String) = text.split(" ").filter { it.isNotEmpty() }

        /**
         * What a mention shares with the name is taken out of it, two words at least or the whole
         * mention. The producer's own words stay: Margaux is also an appellation.
         */
        private fun without(name: String, mention: String?, producer: String?): String {
            if (mention == null) return name
            val words = words(name)
            val keys = words.map(::key)
            val sought = words(mention).map(::key)
            val house = producer?.let { words(it).map(::key) }.orEmpty()
            val kept = keys.indices.firstOrNull { house.isNotEmpty() && keys.drop(it).startsWith(house) }
                ?.let { it until it + house.size } ?: IntRange.EMPTY
            var from = 0
            var to = 0
            for (start in keys.indices) for (first in sought.indices) {
                var length = 0
                while (start + length < keys.size && first + length < sought.size && start + length !in kept &&
                    keys[start + length] == sought[first + length]
                ) length++
                if (length > to - from) {
                    from = start
                    to = start + length
                }
            }
            val shared = to - from
            if (shared == 0 || (shared < 2 && shared != sought.size)) return name
            // The year of the 1855 classification goes with it, even when the mention leaves it out.
            for (tail in listOf(listOf("en", "1855"), listOf("1855"))) if (keys.drop(to).startsWith(tail)) to += tail.size
            val rest = words.take(from) + words.drop(to)
            if (rest.none { key(it) !in generic }) return name
            return rest.joinToString(" ").trim(' ', ',', '-', '·')
        }

        private fun List<String>.startsWith(other: List<String>) = size >= other.size && take(other.size) == other

        private fun key(word: String): String {
            val folded = word.folded().replace(punctuation, "")
            return if (folded in setOf("premier", "1ere", "premiere")) "1er" else folded
        }
    }
}
