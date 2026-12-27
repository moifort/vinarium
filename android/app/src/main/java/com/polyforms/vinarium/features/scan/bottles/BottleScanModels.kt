package com.polyforms.vinarium.features.scan.bottles

import androidx.compose.ui.unit.coerceAtLeast
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.Destination
import com.polyforms.vinarium.features.cellar.LETTERED_ROWS
import com.polyforms.vinarium.features.cellar.rowLetter
import com.polyforms.vinarium.features.scan.AddedBottle
import com.polyforms.vinarium.features.scan.ScanResult
import com.polyforms.vinarium.features.wines.WineDetail
import com.polyforms.vinarium.features.wines.places
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor

/**
 * One wine found on a photo of several bottles: the bottles that carry the same label, gathered on one
 * line. Nothing is saved yet; the reader counts, corrects or drops it first.
 */
data class DetectedWine(
    /** Its place on the checklist, stable for the life of the list. */
    val id: Int,
    val label: ScanResult,
    /** The bottles to add; starts at what the photo shows. */
    val count: Int,
    /** The reader's bottles of this wine already standing in a cellar. */
    val inCellar: Int = 0,
    /** The wine cases of this wine; none when its bottles stand loose. */
    val cases: Int = 0,
    /** The bottles the photo showed, whatever the reader makes of them since. */
    val detected: Int = count,
    /** Nothing on the case says how many bottles it holds: the reader has to. */
    val needsCount: Boolean = cases > 0 && label.caseSize == null,
) {
    /** The number the reader gives, which settles a case that did not say its own. */
    fun counted(count: Int) = copy(count = count, needsCount = false)

    /** A label the model could not read cannot be added until the reader names it. */
    val isNamed: Boolean get() = label.recognized && label.name.isNotBlank()

    /** The line under the name: the vintage and where the wine comes from, or what the drink is and its region. */
    val details: String
        get() {
            val kind = label.beverageType.kindLabel(label.subtype)
            val parts = if (label.beverageType == BeverageType.WINE) listOf(label.vintage?.toString(), label.appellation ?: label.region) else listOf(kind, label.region ?: label.country)
            return parts.filterNot { it.isNullOrEmpty() }.joinToString(" · ").ifEmpty { kind }
        }

    /** The producer, unless the name already carries it. */
    val producer: String? get() = Wine.overline(label.domain, label.name)

    /** The bottle as the whole flow draws it, before and after it is written. */
    val look: WineDetail
        get() = WineDetail(
            // Steady from the checklist to the last screen, so its glass never changes.
            id = "scan-$id", name = label.name, beverageType = label.beverageType, color = label.color, subtype = label.subtype, domain = label.domain, vintage = label.vintage,
            appellation = label.appellation, region = label.region, country = label.country, classification = label.classification, labelTraits = label.labelTraits,
        )
}

/** "4 bouteilles et 1 caisse détectées": what the photo showed, the bottles of a case left to the case. */
val List<DetectedWine>.summary: String
    get() {
        val bottles = filter { it.cases == 0 }.sumOf { it.detected }
        val cases = sumOf { it.cases }
        return when {
            cases == 0 -> L("%lld bouteilles détectées", bottles)
            bottles == 0 -> L("%lld caisses détectées", cases)
            else -> L("%@ et %@ détectées", L("%lld bouteilles", bottles), L("%lld caisses", cases))
        }
    }

/** What is drawn while nothing is known of the bottles: the plain vineyard, whose light sky keeps the clock readable. */
val unknownDrink = WineDetail(id = "scan", name = "")

/** The drink whose landscape stands for the batch: a wine first. */
fun List<WineDetail>.scene(): WineDetail = firstOrNull { it.beverageType == BeverageType.WINE } ?: firstOrNull() ?: unknownDrink

/** One bottle to place, with the line of the checklist it came from. */
data class BottleToPlace(
    val id: String,
    /** The same for every bottle of one wine. */
    val line: Int,
    val producer: String?,
    val details: String,
    val look: WineDetail,
    /** The wine cases its line came in; none for a loose bottle. */
    val cases: Int = 0,
) {
    companion object {
        fun of(bottle: AddedBottle, wine: DetectedWine) = BottleToPlace(bottle.id, wine.id, wine.producer, wine.details, wine.look, wine.cases)

        /** A bottle that cannot be told which line it came from: its own line. */
        fun of(bottle: AddedBottle, line: Int) = BottleToPlace(
            bottle.id, line, null, bottle.vintage?.toString() ?: bottle.beverageType.label,
            WineDetail(bottle.id, bottle.name, bottle.beverageType, bottle.color, vintage = bottle.vintage),
        )
    }
}

/** Where a bottle went. */
data class BottlePlacement(
    val spot: Destination,
    val place: BottlePlace,
    val cellarName: String,
    /** It was set down with its case. */
    val inCase: Boolean = false,
)

/** A cellar as the placement draws it: its size and the slots taken. */
data class CellarSlots(
    val cellars: List<CellarSummary>,
    val isOpen: Boolean,
    val rows: Int,
    val columns: Int,
    /** The slots taken, as "A2". */
    val occupied: Set<String>,
) {
    /** Row by row, every slot of the cellar. */
    val slots: List<List<String>> = List(rows.coerceIn(0, LETTERED_ROWS)) { row -> List(columns.coerceAtLeast(0)) { "${rowLetter(row)}${it + 1}" } }

    /** The next free slot, in reading order. */
    val firstFree: String? get() = slots.flatten().firstOrNull { it !in occupied }
}

/** What the closing screen lists: one line per wine, with where its bottles went. */
data class PlacedBatch(
    val id: String,
    val producer: String?,
    val look: WineDetail,
    val bottles: Int,
    /** The wine cases its bottles came in. */
    val cases: Int = 0,
    /** Where the bottles went, in placement order; empty when every bottle waits outside. */
    val placements: List<BottlePlacement> = emptyList(),
) {
    val outside: Int get() = bottles - placements.size

    /** The places of one cellar; those left in their case apart. */
    data class Group(val cellarName: String, val isCase: Boolean, val count: Int, val slots: List<String>)

    /** In the order the bottles went in. */
    val groups: List<Group>
        get() = placements.groupBy { it.cellarName to it.inCase }.map { (id, places) ->
            Group(id.first, id.second, places.size, places.mapNotNull { (it.place as? BottlePlace.Slot)?.text })
        }
}

/** What the reader changes of a bottle read wrong, or not read at all. */
data class BottleCorrection(val type: BeverageType, val name: String, val producer: String, val vintage: String, val color: WineColor) {
    /** A name, and a vintage that is a year when there is one. */
    val isValid: Boolean get() = name.isNotBlank() && (type != BeverageType.WINE || vintage.isEmpty() || vintage.length == 4 && (vintage.toIntOrNull() ?: 0) >= 1800)

    /**
     * The label as corrected: what was typed wins, the rest of the reading stays, unless the drink is
     * another one, whose origin and drawing were then read wrong too.
     */
    fun applied(label: ScanResult): ScanResult {
        val isWine = type == BeverageType.WINE
        // The glass and the wine seen through it were those of the other colour.
        val traits = if (isWine && color != (label.color ?: WineColor.RED)) label.labelTraits?.copy(glassColor = null, liquidColor = null) else label.labelTraits
        val typed = ScanResult(
            name = name.trim(), beverageType = type, domain = producer.trim().ifEmpty { null }, vintage = if (isWine) vintage.toIntOrNull() else null,
            color = if (isWine) color else null, isCase = label.isCase, caseSize = label.caseSize,
        )
        return if (type != label.beverageType) typed else label.copy(
            recognized = true, name = typed.name, domain = typed.domain, vintage = typed.vintage, color = typed.color, labelTraits = traits,
        )
    }

    companion object {
        fun of(label: ScanResult) = BottleCorrection(
            label.beverageType, if (label.recognized) label.name else "", label.domain.orEmpty(), label.vintage?.toString().orEmpty(), label.color ?: WineColor.RED,
        )
    }
}
