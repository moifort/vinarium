package com.polyforms.vinarium.features.cellar

import androidx.compose.runtime.key
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineTint
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.folded
import java.time.Year

/** One wine of the cave, as its cards draw it. */
data class CaveCard(
    /** The cuvée's key. */
    val id: String,
    /** The bottle the card opens. */
    val wine: Wine,
    /** Worked out once, so a card drawn again does not. */
    val style: BottleStyle,
    val label: LabelText,
    val subtitle: String?,
    /** Every bottle's slot in the cellars shown. */
    val slots: List<CuveeSlot>,
    /** What a search reads of the wine. */
    val facts: CaveSearchFacts,
    /** What the bottle its card stands for cost, without cents; null when no price was entered. */
    val price: String?,
) {
    val title: String get() = wine.name
    val tint: WineTint get() = WineTint.of(wine.beverageType, wine.subtype, wine.color)
    val spoken: String get() = listOfNotNull(title, if (wine.isFavorite) L("Favori") else null, subtitle, price).joinToString(", ")

    /** The same wine on the card of a bottle of its own price. */
    fun priced(euros: Double?) = copy(price = priceTag(euros))

    /**
     * The rail the wine goes on in a cellar without slots: a wine's colour, or "Pétillant" whatever
     * its colour; a spirit's own kind ("Whisky"); else the drink ("Bière").
     */
    val kind: String
        get() = when (wine.beverageType) {
            BeverageType.WINE -> if (wine.subtype == BeverageSubtype.SPARKLING) wine.beverageType.kindLabel(wine.subtype) else wine.color?.label ?: wine.beverageType.label
            BeverageType.SPIRIT -> wine.beverageType.kindLabel(wine.subtype)
            else -> wine.beverageType.label
        }

    /** Where that rail stands: the wines first, always in the same order, then the other drinks, which share one rank. */
    val kindRank: Int
        get() = when {
            wine.beverageType != BeverageType.WINE -> 5
            wine.subtype == BeverageSubtype.SPARKLING -> 3
            else -> wine.color?.ordinal ?: 4
        }

    companion object {
        fun of(cuvee: CellarCuvee, year: Int = Year.now().value): CaveCard {
            val wine = cuvee.wine
            val style = BottleStyle.of(wine.id, wine.beverageType, wine.subtype, wine.color, wine.labelFamily, wine.labelTraits, wine.vintage, year)
            return CaveCard(
                cuvee.key, wine, style, LabelText(wine.domain, wine.name, wine.vintage, wine.appellation, null, style.kind),
                listOfNotNull(wine.vintage?.toString(), wine.listDomain).joinToString(" · ").ifEmpty { null },
                cuvee.slots, CaveSearchFacts.of(wine), priceTag(wine.purchasePrice),
            )
        }

        fun priceTag(euros: Double?): String? = euros?.takeIf { it.isFinite() && it > 0 }?.let { Money.formatted(it, 0) }
    }
}

/** What the cave shows for the cellar on screen, its bottles and its search (`CellarPage.Rails`). */
data class CaveRails(
    /** The wine cases beside the slots of the cellar on screen. */
    val cases: Row? = null,
    val rows: List<Row> = emptyList(),
    val kinds: List<Row> = emptyList(),
    val cellars: List<Cellar> = emptyList(),
    /** What a search finds, in the order met along the cellars; null without a search. The rails are then empty. */
    val results: List<Found>? = null,
    /** What the line above the rails says of the slots. */
    val freeSlots: FreeSlots = FreeSlots.Uncounted,
    /** The tags the search field offers. */
    val offer: CaveSearch.Offer = CaveSearch.Offer(),
) {
    val isEmpty: Boolean get() = cases == null && rows.isEmpty() && kinds.isEmpty() && cellars.isEmpty() && results.isNullOrEmpty()

    sealed interface FreeSlots {
        /** A cellar without slots, or without a bottle to hide. */
        data object Uncounted : FreeSlots
        data object Full : FreeSlots
        data class Count(val count: Int) : FreeSlots
    }

    data class Entry(
        val id: String,
        val content: Content,
        val slots: List<CuveeSlot>,
        /** Its one tag: a slot, or a run of neighbours in a large cellar; null without slots. */
        val position: String?,
        /** How many bottles without a slot the card stands for; their `slots` only order them. */
        val count: Int? = null,
        /** They stand in a wine case, beside the slots of their cellar. */
        val isCase: Boolean = false,
    ) {
        /** The bottle's slot is "A2" as the server writes it. */
        fun holds(position: String): Boolean = count == null && slots.any { it.label == position }
    }

    sealed interface Content {
        data class Bottle(val card: CaveCard, val bottleID: String) : Content

        /** A free slot, or in a reserve the first of a run of them. */
        data class Free(val target: SlotTarget) : Content
    }

    data class Row(val id: String, val label: String, val entries: List<Entry>, val twoLines: Boolean)

    data class Cellar(val cellar: CellarSummary, val entries: List<Entry>, val twoLines: Boolean, val note: Note? = null)

    /** Why a cellar shows no free slot. */
    enum class Note(private val key: String) {
        FULL("Cave pleine"), SLOTLESS("Sans emplacement numéroté");

        val text: String get() = L(key)
    }

    /** A wine the search found, or the free slot it asked for. */
    data class Found(val id: String, val content: Content, /** The cellars holding it, in the household's order. */ val lines: List<Line>) {
        data class Line(
            val stock: CellarStock,
            /** The slots found there, in grid order. */
            val slots: List<CuveeSlot>,
            /** How many bottles stand beside the slots, in wine cases. */
            val cased: Int = 0,
            /** What the unfolded map shows; null when the line does not unfold. */
            val reserve: Reserve? = null,
        )

        fun holds(position: String, cellarID: String): Boolean = lines.any { line -> line.stock.id == cellarID && line.slots.any { it.label == position } }
    }

    /** A wine's bottles in a large reserve. */
    data class Reserve(val name: String, val rows: Int, val cols: Int, val bottles: List<CuveeSlot>) {
        /** The bottles, neighbours on a row gathered into one run. */
        val runs: List<List<CuveeSlot>> get() = CellarStock.runs(bottles)
    }

    /** The found card unfolded, and the cellar whose map it shows. */
    data class Unfolded(val foundID: String, val cellarID: String)

    /** One line of the grid of what is found: two cards, or the unfolded one alone, with its reserve. */
    data class FoundRow(val cards: List<Found>, val reserve: Reserve? = null)

    companion object {
        /** Up to this many rails, a page stacks two lines on each so it is not left half empty. */
        private const val FEW_RAILS = 3
        private const val BLOCK = 5

        fun of(
            cards: List<CaveCard>, cellars: List<CellarSummary>, selectedID: String?, freeOnly: Boolean, knowsFreeSlots: Boolean,
            search: CaveSearch = CaveSearch(), year: Int = Year.now().value,
        ): CaveRails {
            val active = cellars.singleOrNull() ?: cellars.firstOrNull { it.id == selectedID }
            val shown = active?.let(::listOf) ?: cellars
            val rowCount = rowCount(shown)
            val offer = search.offer(cards, rowCount, namesRows = active?.isOpen == false, year)
            search.filter(rowCount)?.let { return CaveRails(results = found(it, cards, shown, knowsFreeSlots, year), offer = offer) }
            val freeSlots = countFreeSlots(shown, cards, knowsFreeSlots)
            // Checked before moving to a cellar with nothing to check: it shows its bottles.
            val onlyFree = freeOnly && freeSlots is FreeSlots.Count
            return when {
                active?.isOpen == true -> CaveRails(kinds = kindRails(cards, active), offer = offer)
                cellars.size == 1 || selectedID != null -> CaveRails(
                    cases = caseRail(if (onlyFree) emptyList() else cards, active),
                    rows = rowRails(if (onlyFree) emptyList() else cards, active, if (knowsFreeSlots && active != null) freeSlots(active, cards) else emptyList()),
                    freeSlots = freeSlots, offer = offer,
                )
                else -> CaveRails(
                    cellars = if (!onlyFree) cellarRails(cards, cellars) else if (knowsFreeSlots) freeCellarRails(cards, cellars) else emptyList(),
                    freeSlots = freeSlots, offer = offer,
                )
            }
        }

        /** How many rows the largest of these cellars has, named by a letter each. */
        fun rowCount(cellars: List<CellarSummary>): Int = cellars.filter { !it.isOpen }.maxOfOrNull { minOf(it.rows, LETTERED_ROWS) } ?: 0

        /** The unfolded card waits for the line begun before it to be filled, so it leaves no hole beside a card. */
        fun foundRows(results: List<Found>, unfolded: Unfolded?): List<FoundRow> {
            val rows = mutableListOf<FoundRow>()
            var pending: Found? = null
            var waiting: FoundRow? = null
            for (found in results) {
                val reserve = if (found.id == unfolded?.foundID) found.lines.firstOrNull { it.stock.id == unfolded.cellarID }?.reserve else null
                val first = pending
                if (reserve != null) {
                    val row = FoundRow(listOf(found), reserve)
                    if (first == null) rows += row else waiting = row
                } else if (first != null) {
                    rows += FoundRow(listOf(first, found))
                    pending = null
                    waiting?.let(rows::add)
                    waiting = null
                } else {
                    pending = found
                }
            }
            pending?.let { rows += FoundRow(listOf(it)) }
            waiting?.let(rows::add)
            return rows
        }

        private class Ranked(val cellar: Int, val isLoose: Boolean, val slot: CuveeSlot, val title: String, val found: Found)

        /**
         * A card per wine found in the cellars on screen, at the price of the bottle it opens, with a
         * line per cellar. Free slots are put aside, except the only one asked for by its name.
         */
        private fun found(filter: CaveSearch.Filter, cards: List<CaveCard>, shown: List<CellarSummary>, knowsFreeSlots: Boolean, year: Int): List<Found> {
            val names = shown.map { CaveSearch.folded(it.displayName) }
            val ranked = mutableListOf<Ranked>()
            for (card in cards) {
                if (!filter.holds(card.facts, year)) continue
                val lines = mutableListOf<Found.Line>()
                var first: Triple<Int, CuveeSlot, Boolean>? = null
                for ((index, cellar) in shown.withIndex()) {
                    if (!filter.holdsWords(card.facts, names[index])) continue
                    val bottles = card.slots.filter { it.cellarID == cellar.id && filter.holds(it) }.sortedWith(alongTheCellar)
                    // Whatever the server says of a slot in a cellar that keeps none.
                    val (placed, loose) = bottles.partition { !cellar.isOpen && it.hasSlot }
                    val bottle = placed.firstOrNull() ?: loose.firstOrNull() ?: continue
                    if (first == null) first = Triple(index, bottle, placed.isEmpty())
                    lines += line(cellar, placed, loose)
                }
                val (cellar, slot, isLoose) = first ?: continue
                ranked += Ranked(cellar, isLoose, slot, card.title, Found(card.id, Content.Bottle(card.priced(slot.price), slot.beverageID), lines))
            }
            val only = filter.onlySlot
            if (knowsFreeSlots && only != null) for ((index, cellar) in shown.withIndex()) {
                val slot = freeSlots(cellar, cards).firstOrNull { it.rowLabel == only.row && it.colLabel == only.col } ?: continue
                val line = Found.Line(CellarStock.of(cellar.id, cellar.displayName, cellar.rows, cellar.cols, listOf(slot)), listOf(slot))
                ranked += Ranked(index, false, slot, "", Found("free-${cellar.id}", Content.Free(target(cellar, slot)), listOf(line)))
            }
            return ranked.sortedWith(compareBy<Ranked>({ it.cellar }, { it.isLoose }, { it.slot.row }, { it.slot.col }, { it.title })).map { it.found }
        }

        /** One cellar's share of a wine found, unfolding when the cellar is a large reserve. */
        private fun line(cellar: CellarSummary, placed: List<CuveeSlot>, loose: List<CuveeSlot>): Found.Line {
            val stock = CellarStock.of(cellar.id, cellar.displayName, cellar.rows, cellar.cols, placed + loose.map { it.copy(hasSlot = false) })
            return Found.Line(
                stock, placed, if (cellar.isOpen) 0 else loose.size,
                if (stock.plan is CellarStock.Plan.Zones) Reserve(stock.name, cellar.rows, cellar.cols, placed) else null,
            )
        }

        /** The slots left across these cellars. Until every bottle is loaded the server's own count of each cellar stands in, so the line does not wait for them. */
        private fun countFreeSlots(cellars: List<CellarSummary>, cards: List<CaveCard>, knowsFreeSlots: Boolean): FreeSlots {
            var free = 0
            var filled = 0
            for (cellar in cellars) {
                if (cellar.isOpen) continue
                val rows = minOf(cellar.rows, LETTERED_ROWS)
                val slots = rows * cellar.cols
                val taken = if (knowsFreeSlots) filledSlots(cellar, cards).count { (row, col) -> row < rows && col < cellar.cols } else minOf(cellar.placedCount, slots)
                free += slots - taken
                filled += taken
            }
            return if (filled == 0) FreeSlots.Uncounted else if (free == 0) FreeSlots.Full else FreeSlots.Count(free)
        }

        /** Every cellar with its free slots alone, neighbours gathered in a run. A cellar with none keeps its place and says why. */
        private fun freeCellarRails(cards: List<CaveCard>, cellars: List<CellarSummary>): List<Cellar> = cellars.map { cellar ->
            if (cellar.isOpen) return@map Cellar(cellar, emptyList(), false, Note.SLOTLESS)
            val slots = freeSlots(cellar, cards)
            if (slots.isEmpty()) return@map Cellar(cellar, emptyList(), false, Note.FULL)
            val entries = freeEntries(slots, cellar, gathers = true, namesRow = true)
            Cellar(cellar, entries, (cellars.size <= FEW_RAILS || cellar.isLarge) && entries.size > 2)
        }

        /**
         * The rails of a cellar without slots, one per kind: the wines by colour, then the other drinks in
         * the order their first bottle came in. A few rails stack two lines.
         */
        private fun kindRails(cards: List<CaveCard>, cellar: CellarSummary): List<Row> {
            // Every bottle of the cellar is shown, whatever the server says of its slot.
            val byKind = cards.mapNotNull { card ->
                slotlessEntry(card, card.slots.filter { it.cellarID == cellar.id }.map { it.copy(hasSlot = false) }, cellar.id)?.let { card to it }
            }.groupBy({ it.first.kind to it.first.kindRank }, { it.second })
            return byKind.map { (kind, entries) -> kind.second to Row(kind.first, kind.first, entries.sortedWith(inOrder), byKind.size <= FEW_RAILS && entries.size > 2) }
                .sortedWith(compareBy<Pair<Int, Row>> { it.first }.thenComparing({ it.second.entries[0] }, inOrder))
                .map { it.second }
        }

        /**
         * One cellar's rails: one per row for small and wide cellars, or blocks of five rows for a large
         * reserve. A wide cellar stacks two lines whenever a rail holds more than two cards.
         */
        private fun rowRails(cards: List<CaveCard>, cellar: CellarSummary?, slotsLeft: List<CuveeSlot>): List<Row> {
            val isWide = (cellar?.cols ?: 0) > CellarStock.RESERVE_SIDE
            val isReserve = (cellar?.rows ?: 0) > CellarStock.RESERVE_SIDE
            fun key(slot: CuveeSlot) = if (isReserve) slot.row / BLOCK else slot.row
            val gathers = isWide || isReserve
            val free = slotsLeft.groupBy(::key)
            val entries = sortedMapOf<Int, MutableList<Entry>>()
            for (card in cards) {
                card.slots.filter { it.hasSlot && (cellar == null || it.cellarID == cellar.id) }.groupBy(::key).forEach { (key, slots) ->
                    entries.getOrPut(key) { mutableListOf() } += wineEntries(card, slots, "$key", gathers, namesRow = isReserve)
                }
            }
            if (cellar != null) free.forEach { (key, slots) -> entries.getOrPut(key) { mutableListOf() } += freeEntries(slots, cellar, gathers, namesRow = isReserve) }
            return entries.map { (key, found) ->
                val label = if (isReserve) blockLabel(key * BLOCK, cellar?.rows ?: (key * BLOCK + BLOCK)) else found[0].slots[0].rowLabel
                Row(label, label, found.sortedWith(inOrder), gathers && found.size > 2)
            }
        }

        /** The bottles standing on no slot of a cellar that has some: the wine cases set down whole, a card per wine. */
        private fun caseRail(cards: List<CaveCard>, cellar: CellarSummary?): Row? =
            cards.mapNotNull { card -> slotlessEntry(card, card.slots.filter { cellar == null || it.cellarID == cellar.id }, "row", isCase = true) }
                .sortedWith(inOrder).ifEmpty { null }?.let { Row("cases", "", it, false) }

        /**
         * Every cellar as its own rail, in the household's order. Up to three stack two lines each so they
         * fill the page; from four on, only the cellars too large for a single line do.
         */
        private fun cellarRails(cards: List<CaveCard>, cellars: List<CellarSummary>): List<Cellar> {
            val byCellar = cards.flatMap { card -> card.slots.groupBy { it.cellarID }.map { (cellar, slots) -> cellar to (card to slots) } }.groupBy({ it.first }, { it.second })
            // `placedCount` counts the cellars whose bottles are on a page not loaded yet, so the rails keep their lines when it arrives.
            val isFew = cellars.count { it.placedCount > 0 || it.id in byCellar } <= FEW_RAILS
            return cellars.mapNotNull { cellar ->
                val pairs = byCellar[cellar.id] ?: return@mapNotNull null
                val loose = pairs.mapNotNull { (card, slots) -> slotlessEntry(card, slots, cellar.id, isCase = !cellar.isOpen) }
                val placed = pairs.flatMap { (card, slots) -> wineEntries(card, slots.filter { it.hasSlot }, cellar.id, cellar.isLarge, namesRow = true) }
                val entries = placed.sortedWith(inOrder) + loose.sortedWith(inOrder)
                Cellar(cellar, entries, (isFew || cellar.isLarge) && entries.size > 2)
            }
        }

        private val CellarSummary.isLarge get() = CellarStock.isReserve(rows, cols)

        /** The cellar's slots no bottle fills, in its physical order. */
        private fun freeSlots(cellar: CellarSummary, cards: List<CaveCard>): List<CuveeSlot> {
            if (cellar.isOpen) return emptyList()
            val filled = filledSlots(cellar, cards)
            return (0 until minOf(cellar.rows, LETTERED_ROWS)).flatMap { row ->
                (0 until cellar.cols).filter { (row to it) !in filled }.map { CuveeSlot("", cellar.id, row, it, rowLetter(row), it + 1) }
            }
        }

        private fun filledSlots(cellar: CellarSummary, cards: List<CaveCard>): Set<Pair<Int, Int>> =
            cards.flatMapTo(HashSet()) { card -> card.slots.filter { it.cellarID == cellar.id && it.hasSlot }.map { it.row to it.col } }

        /**
         * One card per bottle, each at its own slot, or in a large cellar per run of neighbours of the same
         * wine bought at the same price. Only a search gathers a wine's slots on one card.
         */
        private fun wineEntries(card: CaveCard, slots: List<CuveeSlot>, prefix: String, gathers: Boolean, namesRow: Boolean): List<Entry> =
            slots.groupBy { it.price }.flatMap { (price, bottles) ->
                val priced = card.priced(price)
                grouped(bottles.sortedWith(alongTheCellar), gathers).map { run ->
                    Entry("$prefix-${card.id}-${run[0].beverageID}", Content.Bottle(priced, run[0].beverageID), run, if (namesRow) CellarStock.runLabel(run) else CellarStock.columnLabel(run))
                }
            }

        /** One card per free slot, or per run of neighbours where a row holds too many of them. */
        private fun freeEntries(slots: List<CuveeSlot>, cellar: CellarSummary, gathers: Boolean, namesRow: Boolean): List<Entry> =
            grouped(slots, gathers).map { run ->
                Entry("free-${run[0].label}", Content.Free(target(cellar, run[0])), run, if (namesRow) CellarStock.runLabel(run) else CellarStock.columnLabel(run))
            }

        private fun grouped(slots: List<CuveeSlot>, gathers: Boolean) = if (gathers) CellarStock.runs(slots) else slots.map(::listOf)

        private fun target(cellar: CellarSummary, slot: CuveeSlot) = SlotTarget(cellar.id, cellar.displayName, slot.rowLabel, slot.colLabel)

        /** A wine's bottles standing without a slot, as one card with their count, at the price of the bottle it opens. */
        private fun slotlessEntry(card: CaveCard, slots: List<CuveeSlot>, prefix: String, isCase: Boolean = false): Entry? {
            val ordered = slots.filter { !it.hasSlot }.sortedWith(alongTheCellar)
            val first = ordered.firstOrNull() ?: return null
            return Entry("$prefix-loose-${card.id}", Content.Bottle(card.priced(first.price), first.beverageID), ordered, null, ordered.size, isCase)
        }

        private fun blockLabel(start: Int, rows: Int): String {
            val end = minOf(start + BLOCK - 1, maxOf(start, rows - 1))
            fun name(row: Int) = if (row < LETTERED_ROWS) rowLetter(row) else "${row + 1}"
            return if (start == end) name(start) else "${name(start)}–${name(end)}"
        }

        private val alongTheCellar = compareBy<CuveeSlot>({ it.row }, { it.col })

        /** The order met along the cellar. */
        private val inOrder = compareBy<Entry>({ it.slots[0].row }, { it.slots[0].col }, { (it.content as? Content.Bottle)?.card?.title.orEmpty() })
    }
}
