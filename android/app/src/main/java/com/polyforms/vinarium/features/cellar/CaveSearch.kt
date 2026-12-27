package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.folded
import java.text.Normalizer
import java.util.Locale

/** A label the cave's search holds in its field: a kind of drink, a moment to open it, a row or a slot. */
sealed interface CaveSearchTag {
    /** Tags of one family add up, tags of different families narrow each other. */
    enum class Family { DRINK, MOMENT, PLACE }

    val family: Family

    /** What TalkBack and the menu read. */
    val name: String

    data class Drink(val kind: DrinkKind) : CaveSearchTag {
        override val family get() = Family.DRINK
        override val name get() = kind.label
    }

    data class Moment(val kind: MomentKind) : CaveSearchTag {
        override val family get() = Family.MOMENT
        override val name get() = kind.phrase
    }

    /** A row of a cellar ("A"), or one of its slots ("A02"). */
    data class Place(val row: String, val col: Int? = null) : CaveSearchTag {
        override val family get() = Family.PLACE
        override val name get() = if (col == null) L("Rangée %@", row) else L("Position %@", position)

        /** "A", or "A02" as the slot's own tag reads it. */
        val position: String get() = if (col == null) row else SlotTarget.label(row, col)
    }
}

enum class DrinkKind(
    private val title: () -> String,
    val isStrong: Boolean = false,
    /** Names a drink goes by in every language ("champagne"), found from their first letters. */
    private val styles: List<String> = emptyList(),
    /** The same drink in the languages served: found whole only, so "ros" does not bring the reds for "rosso". */
    private val translations: List<String> = emptyList(),
) {
    RED({ WineColor.RED.label }, translations = listOf("rouge", "red", "rot", "rojo", "tinto", "rosso", "vermelho", "赤")),
    WHITE({ WineColor.WHITE.label }, translations = listOf("blanc", "white", "weiss", "weiß", "blanco", "bianco", "branco", "白")),
    ROSE({ WineColor.ROSE.label }, translations = listOf("rosé", "rosado", "rosato", "ロゼ")),
    SPARKLING(
        { BeverageSubtype.SPARKLING.label },
        styles = listOf("champagne", "crémant", "effervescent", "mousseux", "bulles", "prosecco", "cava", "spumante", "frizzante", "sparkling"),
        translations = listOf("pétillant", "schaumwein", "sekt", "espumoso", "espumante", "シャンパン", "スパークリング"),
    ),

    /** Every strong drink together, its own kind known or not. */
    SPIRIT({ BeverageType.SPIRIT.label }, true, listOf("alcool"), listOf("spiritueux", "spirit", "spirits", "spirituosen", "destilado", "distillato", "蒸留酒")),
    WHISKY({ BeverageSubtype.WHISKY.label }, true, listOf("whiskey", "bourbon", "scotch"), listOf("whisky", "ウイスキー")),
    RUM({ BeverageSubtype.RUM.label }, true, translations = listOf("rhum", "rum", "ron", "ラム")),
    GIN({ BeverageSubtype.GIN.label }, true, translations = listOf("gin", "ジン")),
    VODKA({ BeverageSubtype.VODKA.label }, true, translations = listOf("vodka", "wodka", "ウォッカ")),
    COGNAC({ BeverageSubtype.COGNAC.label }, true, translations = listOf("cognac", "コニャック")),
    ARMAGNAC({ BeverageSubtype.ARMAGNAC.label }, true, translations = listOf("armagnac")),
    TEQUILA({ BeverageSubtype.TEQUILA.label }, true, listOf("mezcal"), listOf("tequila", "テキーラ")),
    LIQUEUR({ BeverageSubtype.LIQUEUR.label }, true, translations = listOf("liqueur", "likör", "licor", "liquore", "リキュール")),
    EAU_DE_VIE({ BeverageSubtype.EAU_DE_VIE.label }, true, listOf("grappa", "marc"), listOf("aguardiente", "acquavite", "obstbrand")),
    BEER({ BeverageType.BEER.label }, translations = listOf("bière", "beer", "bier", "cerveza", "birra", "cerveja", "ビール")),
    SAKE({ BeverageType.SAKE.label }, translations = listOf("saké", "日本酒", "酒")),
    CIDER({ BeverageType.CIDER.label }, translations = listOf("cidre", "cider", "apfelwein", "sidra", "sidro", "シードル"));

    val label: String get() = title()

    fun covers(drink: DrinkKind): Boolean = this == drink || (this == SPIRIT && drink.isStrong)

    internal fun isMeant(word: String) = isMeant(word, listOf(label) + styles, translations)

    companion object {
        /**
         * The drink a bottle is found under: a sparkling wine whatever its colour, as on the rails of a
         * cellar without slots. Null when nothing says what it is.
         */
        fun of(type: BeverageType, subtype: BeverageSubtype?, color: WineColor?): DrinkKind? = when (type) {
            BeverageType.WINE -> if (subtype == BeverageSubtype.SPARKLING) SPARKLING else color?.let { valueOf(it.name) }
            BeverageType.SPIRIT -> entries.firstOrNull { it.isStrong && it.name == subtype?.name } ?: SPIRIT
            BeverageType.BEER -> BEER
            BeverageType.SAKE -> SAKE
            BeverageType.CIDER -> CIDER
            BeverageType.OTHER -> null
        }
    }
}

/** When a bottle is best opened, from the dates of its drinking window. */
enum class MomentKind(private val short: String, private val long: String, private val styles: List<String>) {
    READY("Prêt", "Prêt à déguster", listOf("boire", "drink", "trinken", "beber", "bere", "飲")),
    SOON("Vite", "À ouvrir bientôt", listOf("boire", "urgent", "drink", "trinken", "beber", "bere", "飲")),
    KEEP("Garder", "À garder", listOf("garde", "cellar", "lagern", "guardar", "conservare"));

    /** One word, for the tag. */
    val label: String get() = L(short)

    /** The whole phrase, for the menu and TalkBack. */
    val phrase: String get() = L(long)

    /** The home's own rules; a bottle without dates is in no moment. */
    fun holds(from: Int?, until: Int?, year: Int): Boolean = when (this) {
        READY -> (from != null || until != null) && (from ?: year) <= year && (until ?: year) >= year
        SOON -> until != null && until <= year + 1
        KEEP -> from != null && from > year
    }

    internal fun isMeant(word: String) = isMeant(word, listOf(label, phrase) + styles, emptyList())
}

private fun isMeant(word: String, starting: List<String>, whole: List<String>) =
    starting.any { name -> words(name).any { it.startsWith(word) } } || whole.any { fold(it) == word }

private fun CaveSearchTag.isMeant(word: String) = when (this) {
    is CaveSearchTag.Drink -> kind.isMeant(word)
    is CaveSearchTag.Moment -> kind.isMeant(word)
    is CaveSearchTag.Place -> false
}

private val accents = Regex("\\p{Mn}+")
private val spaces = Regex("\\s+")

/** Without case nor accents. The Japanese voicing marks are part of the letter: they stay. */
private fun fold(text: String) = Normalizer.normalize(Normalizer.normalize(text, Normalizer.Form.NFD).replace(accents) { if (it.value.any { mark -> mark in '\u3099'..'\u309A' }) it.value else "" }, Normalizer.Form.NFC).lowercase(Locale.ROOT)

private fun words(text: String) = fold(text).split(spaces).filter(String::isNotEmpty)

/** What a bottle is searched on, worked out once per wine. */
data class CaveSearchFacts(val drink: DrinkKind?, val drinkFrom: Int?, val drinkUntil: Int?, /** The wine's own words, folded. */ val text: String) {
    companion object {
        fun of(wine: Wine) = CaveSearchFacts(
            DrinkKind.of(wine.beverageType, wine.subtype, wine.color), wine.drinkFrom, wine.drinkUntil,
            fold(listOfNotNull(wine.name, wine.domain, wine.appellation, wine.region, wine.vintage?.toString()).joinToString(" ")),
        )
    }
}

/**
 * The cave's search: its tags, and what is being typed after them. It is answered from the bottles
 * already loaded, without asking the server (`CaveSearch.swift`).
 */
data class CaveSearch(val tags: List<CaveSearchTag> = emptyList(), val text: String = "") {
    private val typed: String get() = text.trim()
    val isActive: Boolean get() = tags.isNotEmpty() || typed.isNotEmpty()

    /** A tag takes the place of the text it was typed or picked from. */
    fun adding(tag: CaveSearchTag) = CaveSearch(adding(tag, tags))

    fun removing(tag: CaveSearchTag) = copy(tags = tags - tag)

    fun replacing(tag: CaveSearchTag, other: CaveSearchTag) = copy(tags = tags.map { if (it == tag) other else it }.distinct())

    /** A slot typed in full ("a2", "A 02") becomes its tag; null for a word, which never does by itself. */
    fun placed(rows: Int): CaveSearch? = (typedPlace(rows) as? TypedPlace.Slot)?.let { adding(it.tag) }

    private sealed interface TypedPlace {
        /** "a", "a0": which row, not yet which slot. */
        class Row(val row: String, val digits: String) : TypedPlace
        class Slot(val tag: CaveSearchTag.Place) : TypedPlace
    }

    /** The text as a row or a slot of the cellars shown, which have up to `rows` rows. */
    private fun typedPlace(rows: Int): TypedPlace? {
        val (letter, digits) = place.matchEntire(typed)?.destructured ?: return null
        val row = letter.uppercase()
        if (row[0] - 'A' >= rows) return null
        val col = digits.toIntOrNull() ?: 0
        return if (col > 0) TypedPlace.Slot(CaveSearchTag.Place(row, col)) else TypedPlace.Row(row, digits)
    }

    /** What the bottles are held against: the tags, the slot being typed among them, and the words left. */
    class Filter(private val tags: List<CaveSearchTag>, private val words: List<String> = emptyList()) {
        private val drinks = tags.filterIsInstance<CaveSearchTag.Drink>().map { it.kind }
        private val moments = tags.filterIsInstance<CaveSearchTag.Moment>().map { it.kind }
        private val places = tags.filterIsInstance<CaveSearchTag.Place>()

        /** The drinks each word names: "bulles" finds the sparkling wines too. */
        private val drinksMeant = words.map { word -> DrinkKind.entries.filter { it.isMeant(word) } }

        /** The only slot asked for, which shows even when it is free. */
        val onlySlot: CaveSearchTag.Place? get() = (tags.singleOrNull() as? CaveSearchTag.Place)?.takeIf { words.isEmpty() && it.col != null }

        fun holds(facts: CaveSearchFacts, year: Int): Boolean =
            (drinks.isEmpty() || (facts.drink != null && drinks.any { it.covers(facts.drink) })) &&
                (moments.isEmpty() || moments.any { it.holds(facts.drinkFrom, facts.drinkUntil, year) })

        /** A bottle without a slot stands in no row. */
        fun holds(slot: CuveeSlot): Boolean = places.isEmpty() || (slot.hasSlot && places.any { it.row == slot.rowLabel && (it.col == null || it.col == slot.colLabel) })

        /** Every word is found in the wine, its drink or its cellar's name. */
        fun holdsWords(facts: CaveSearchFacts, cellarName: String): Boolean = words.withIndex().all { (index, word) ->
            word in facts.text || word in cellarName || (facts.drink != null && drinksMeant[index].any { it.covers(facts.drink) })
        }
    }

    /** Null when nothing narrows the cave yet: no tag, no text, or a row's letter alone. */
    fun filter(rows: Int): Filter? {
        var kept = tags
        var words = emptyList<String>()
        when (val place = typedPlace(rows)) {
            is TypedPlace.Slot -> kept = adding(place.tag, tags)
            is TypedPlace.Row -> if (place.digits.isNotEmpty()) kept = adding(CaveSearchTag.Place(place.row), tags)
            null -> words = words(typed)
        }
        return if (kept.isEmpty() && words.isEmpty()) null else Filter(kept, words)
    }

    /** The tags to pick from. */
    data class Offer(
        /** One line per family. */
        val lines: List<List<CaveSearchTag>> = emptyList(),
        /** What each tag of the field can be changed for, itself included. */
        val alternatives: Map<CaveSearchTag, List<CaveSearchTag>> = emptyMap(),
    )

    /** Only tags that find something: one of another family must narrow what is found, one of the same family widens it. */
    fun offer(items: List<CaveCard>, rows: Int, namesRows: Boolean, year: Int): Offer {
        fun count(tags: List<CaveSearchTag>): Int {
            val filter = Filter(tags)
            return items.sumOf { item -> if (filter.holds(item.facts, year)) item.slots.count(filter::holds) else 0 }
        }
        val found = count(tags)
        fun narrows(tag: CaveSearchTag): Boolean {
            if (tag in tags) return false
            val gain = count(tags.filter { it.family != tag.family } + tag)
            // What is being typed is meant: it only has to find something.
            if (gain == 0 || tags.isEmpty() || typed.isNotEmpty()) return gain > 0
            val siblings = tags.filter { it.family == tag.family }
            return when {
                siblings.isEmpty() -> gain < found
                tag is CaveSearchTag.Place -> CaveSearchTag.Place(tag.row) !in siblings
                else -> true
            }
        }
        // "Spiritueux" gathers several kinds; alone, a kind says it better.
        val strong = items.mapNotNull { it.facts.drink }.filter { it.isStrong }.toSet()
        val gathers = strong.size > 1 || DrinkKind.SPIRIT in strong
        val drinks = DrinkKind.entries.filter { it != DrinkKind.SPIRIT || gathers }.map(CaveSearchTag::Drink)
        val moments = MomentKind.entries.map(CaveSearchTag::Moment)
        val rowTags = (0 until rows).map { CaveSearchTag.Place(rowLetter(it)) }
        val lines: List<List<CaveSearchTag>> = when (val place = typedPlace(rows)) {
            is TypedPlace.Row -> listOf((if (place.digits.isEmpty()) listOf(CaveSearchTag.Place(place.row)) else emptyList()) + slots(place.row, place.digits, items))
            is TypedPlace.Slot -> listOf(slots(place.tag.row, "${place.tag.col}", items))
            null -> {
                val word = words(typed).lastOrNull()
                when {
                    typed.isEmpty() -> listOf(drinks, moments, if (namesRows) rowTags else emptyList())
                    word != null && (word.length > 1 || word.any { it.code > 127 }) -> listOf((drinks + moments).filter { it.isMeant(word) })
                    else -> emptyList()
                }
            }
        }
        return Offer(
            lines.map { it.filter(::narrows) }.filter { it.isNotEmpty() },
            tags.associateWith { tag ->
                val family = when (tag) {
                    is CaveSearchTag.Drink -> drinks
                    is CaveSearchTag.Moment -> moments
                    is CaveSearchTag.Place -> rowTags
                }
                val others = tags.filter { it.family != tag.family }
                family.filter { it == tag || (it !in tags && count(others + it) > 0) }
            },
        )
    }

    /** The filled slots of a row whose number starts as typed, "0" or not. */
    private fun slots(row: String, digits: String, items: List<CaveCard>): List<CaveSearchTag> {
        val number = digits.trimStart('0')
        return items.flatMap { it.slots }.filter { it.hasSlot && it.rowLabel == row }.map { it.colLabel }.distinct().sorted()
            .filter { col -> "$col".padStart(2, '0').startsWith(digits) || (number.isNotEmpty() && "$col".startsWith(number)) }
            .map { CaveSearchTag.Place(row, it) }
    }

    companion object {
        private val place = Regex("([A-Za-z])[\\s\\-]?(\\d{0,3})")

        /** The way the cellars' names are held against the words typed. */
        internal fun folded(text: String) = fold(text)

        /** A slot narrows its row, a row widens its slots. */
        private fun adding(tag: CaveSearchTag, tags: List<CaveSearchTag>): List<CaveSearchTag> {
            if (tag in tags) return tags
            if (tag !is CaveSearchTag.Place) return tags + tag
            return tags.filter { it !is CaveSearchTag.Place || it.row != tag.row || (tag.col != null && it.col != null) } + tag
        }
    }
}
