package com.polyforms.vinarium.features.scan.bottles

import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.Destination
import com.polyforms.vinarium.features.cellar.rowLetter
import com.polyforms.vinarium.features.scan.AddedBottle
import com.polyforms.vinarium.features.scan.ScanResult
import com.polyforms.vinarium.features.scan.bottles.components.pages.PlacementContent
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.platform.jpeg

/** The photos of the iOS debug gallery (`BottleScanFixtures.swift`). */
object BottleScanFixtures {
    private val pierrelles = label("Les Pierrelles", "Domaine Belle", 2020, "Crozes-Hermitage", WineColor.RED)
    private val mouches = label("Clos des Mouches", "Joseph Drouhin", 2019, "Beaune Premier Cru", WineColor.WHITE)
    private val angel = label("Whispering Angel", "Château d'Esclans", 2023, "Côtes de Provence", WineColor.ROSE)
    private val unread = ScanResult(recognized = false, name = "", beverageType = BeverageType.OTHER)

    /** A shelf of five wines, one of them already in the cellar and one unreadable. */
    val shelf = listOf(
        DetectedWine(0, pierrelles, 3, inCellar = 2), DetectedWine(1, mouches, 2), DetectedWine(2, angel, 1),
        DetectedWine(3, label("Brut Réserve", "Billecart-Salmon", null, "Champagne", WineColor.WHITE), 1), DetectedWine(4, unread.copy(beverageType = BeverageType.WINE), 1),
    )

    /** A shelf of every kind of drink but one: a wine, a whisky, a beer, a cider, a sake. */
    val mixed = listOf(
        DetectedWine(0, pierrelles, 3, inCellar = 2),
        DetectedWine(1, ScanResult(name = "46 French Oaked", domain = "Maker's Mark", beverageType = BeverageType.SPIRIT, subtype = BeverageSubtype.WHISKY, region = "Kentucky", country = "États-Unis"), 1),
        DetectedWine(2, ScanResult(name = "La Chouffe", domain = "Brasserie d'Achouffe", beverageType = BeverageType.BEER, subtype = BeverageSubtype.BLONDE, country = "Belgique"), 1),
        DetectedWine(3, ScanResult(name = "Sidre Original", domain = "Éric Bordelet", beverageType = BeverageType.CIDER, region = "Normandie", country = "France"), 1),
        DetectedWine(4, ScanResult(name = "Dassai 45", domain = "Asahi Shuzo", beverageType = BeverageType.SAKE, subtype = BeverageSubtype.DAIGINJO, country = "Japon"), 1),
    )

    /** Three labels, none of them read. */
    val unreadable = List(3) { DetectedWine(it, unread, 1) }

    /** Loose bottles around a case of six, and a case that does not say what it holds. */
    val withCases = listOf(
        DetectedWine(0, label("Château Talbot", null, 2018, "Saint-Julien", WineColor.RED).copy(isCase = true, caseSize = 6), 6, cases = 1),
        DetectedWine(1, mouches.copy(isCase = true), 1, cases = 1), DetectedWine(2, pierrelles, 3, inCellar = 2), DetectedWine(3, angel, 1),
    )

    val cellars = listOf(CellarSummary("bas", "Cave du bas", isPrimary = true, rows = 4, cols = 6), CellarFixtures.cupboard)
    val plan = CellarSlots(cellars, isOpen = false, rows = 4, columns = 6, occupied = setOf("A1", "A4", "A5", "B2", "B3", "B6", "C1", "C3", "C4", "D3", "D4", "D6"))
    val largePlan = CellarSlots(cellars, isOpen = false, rows = 12, columns = 20, occupied = (0 until 12).flatMap { row -> (1..20 step 3).map { "${rowLetter(row)}$it" } }.toSet())

    val bottle = BottleToPlace.of(AddedBottle("a", "Les Pierrelles", color = WineColor.RED, vintage = 2020), mixed[0])
    val caseBottle = BottleToPlace.of(AddedBottle("case", "Château Talbot", color = WineColor.RED, vintage = 2018), withCases[0])

    /** One bottle, or a case, standing before its cellar. */
    fun placing(bottle: BottleToPlace = this.bottle, plan: CellarSlots = this.plan, count: Int = 1, packing: PlacementContent.Packing = PlacementContent.Packing.Loose, open: Boolean = false) = PlacementContent(
        bottle, 2, 8, if (open) PlacementContent.Cellar.Open(cellars[1].displayName) else PlacementContent.Cellar.Slots(plan.slots, plan.slots.flatten().toSet() - plan.occupied, plan.firstFree),
        count, packing, cellars, if (open) cellars[1] else cellars[0], canGoBack = true,
    )

    /** Bottles in two cellars, one of them without slots, and one left outside. */
    val placed = listOf(placed(mixed[0], "A2", "A3", "A6"), placed(mixed[1], open = 1), placed(mixed[2], "B1"), placed(mixed[3], "B4"), placed(mixed[4]))

    /** A case beside the slots, two in a cellar without any, one half emptied and bottles. */
    val placedCases = listOf(
        cased("0", withCases[0], 1, emptyList(), 6), cased("1", withCases[1], 2, emptyList(), 24, cellars[1]),
        cased("2", withCases[0], 1, listOf("A2", "A3"), 4), placed(mixed[2], "B1").copy(id = "3"),
    )

    /** Answers the shelf and adds whatever is sent, one id per bottle. */
    open class Client : BottleScanClient {
        override suspend fun detect(jpeg: ByteArray) = shelf
        override suspend fun add(wines: List<DetectedWine>) = wines.flatMapIndexed { index, wine ->
            List(wine.count) { AddedBottle("$index-$it", wine.label.name, wine.label.beverageType, wine.label.color, wine.label.vintage) }
        }

        override suspend fun plan(cellarID: String?): CellarSlots? = plan
        override suspend fun place(bottleID: String, spot: Destination, isMove: Boolean) = Unit
    }

    private fun label(name: String, domain: String?, vintage: Int?, appellation: String, color: WineColor) =
        ScanResult(name = name, domain = domain, vintage = vintage, appellation = appellation, color = color, country = "France")

    private fun at(slot: String, cellar: CellarSummary) = BottlePlacement(Destination.Slot(slot.take(1), slot.drop(1).toInt(), cellar.id), BottlePlace.Slot(slot), cellar.displayName)

    private fun placed(wine: DetectedWine, vararg slots: String, open: Int = 0) = PlacedBatch(
        "${wine.id}", wine.producer, wine.look, wine.count,
        placements = slots.map { at(it, cellars[0]) } + List(open) { BottlePlacement(Destination.Open("placard"), BottlePlace.Cellar("Placard"), "Placard") },
    )

    private fun cased(id: String, wine: DetectedWine, cases: Int, slots: List<String>, left: Int, cellar: CellarSummary = cellars[0]) = PlacedBatch(
        id, wine.producer, wine.look, slots.size + left, cases,
        slots.map { at(it, cellar) } + List(left) { BottlePlacement(Destination.BesideSlots(cellar.id), BottlePlace.Cellar(cellar.displayName), cellar.displayName, inCase = true) },
    )
}
