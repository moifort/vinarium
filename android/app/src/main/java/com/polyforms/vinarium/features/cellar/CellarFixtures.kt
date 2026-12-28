package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.features.cellar.components.pages.CaveContent
import com.polyforms.vinarium.features.cellar.components.pages.MoveContent
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.day
import java.time.LocalDate
import java.time.ZoneId

/** The cellars and wines of the iOS debug gallery (`CellarFixtures.swift`). */
object CellarFixtures {
    /** The cave's page as the gallery shows it. */
    fun cave(selectedID: String? = null, search: CaveSearch = CaveSearch(), freeOnly: Boolean = false, cuvees: List<CellarCuvee> = wines + spirits, cellars: List<CellarSummary> = this.cellars + cupboard) = CaveContent(
        cellars, selectedID, search, freeOnly, CaveRails.of(cuvees.map(CaveCard::of).filter { card -> selectedID == null || card.slots.any { it.cellarID == selectedID } }, cellars, selectedID, freeOnly, knowsFreeSlots = true, search), isEmpty = cuvees.isEmpty(),
    )

    /** Small, wide and large cellars. */
    val cellars = listOf(
        CellarSummary("bas", "Cave du bas", isPrimary = true, rows = 5, cols = 6),
        CellarSummary("garage", "Garage", isPrimary = false, rows = 3, cols = 6),
        CellarSummary("large", "Cave large", isPrimary = false, rows = 6, cols = 16),
        CellarSummary("reserve", "Grande réserve", isPrimary = false, rows = 26, cols = 100),
    )

    /** A cellar without slots: the cupboard that keeps the spirits. */
    val cupboard = CellarSummary("placard", "Placard", isPrimary = false, isOpen = true, rows = 1, cols = 1, placedCount = 12)

    /** What the cupboard holds: spirits of several kinds, some in several bottles. */
    val spirits = listOf(
        spirit("lagavulin", "Lagavulin 16 ans", "Lagavulin", BeverageSubtype.WHISKY, 1, 1, 89.0),
        spirit("nikka", "Nikka From The Barrel", "Nikka", BeverageSubtype.WHISKY, 2, 2, 45.0),
        spirit("ardbeg", "Ardbeg 10 ans", "Ardbeg", BeverageSubtype.WHISKY, 4, 1, 52.0),
        spirit("diplomatico", "Reserva Exclusiva", "Diplomático", BeverageSubtype.RUM, 5, 1, 42.0),
        spirit("trois-rivieres", "Cuvée de l’Océan", "Trois Rivières", BeverageSubtype.RUM, 6, 3),
        spirit("citadelle", "Citadelle", "Maison Ferrand", BeverageSubtype.GIN, 9, 1, 28.0),
        spirit("monkey", "Monkey 47", "Black Forest Distillers", BeverageSubtype.GIN, 10, 2, 39.9),
        spirit("prune", "Vieille Prune", "Louis Roque", null, 12, 1),
    )

    /** Wines spread over the cellars. */
    val wines = listOf(
        wine(
            "pavillon", "Pavillon Rouge", "Château Margaux", 2015, WineColor.RED, LabelFamily.CHATEAU, 250.0, isFavorite = true, prices = mapOf(2 to 310.0),
            slots = "bas 0 0, bas 0 4, bas 1 1, garage 0 5, large 0 0, large 0 1, large 0 2, reserve 2 7, reserve 2 8, reserve 2 9, reserve 12 62, reserve 12 63, reserve 23 91",
        ),
        wine("charmes", "Les Charmes", "Domaine Roulot", 2020, WineColor.WHITE, LabelFamily.BURGUNDY, 1250.0, "bas 0 1, bas 2 2, garage 1 2, large 0 3, large 1 13, reserve 5 30, reserve 5 31"),
        wine("bandol", "Bandol Rosé", "Domaine Tempier", 2023, WineColor.ROSE, LabelFamily.PROVENCE, 32.5, "bas 1 0, large 1 0, reserve 5 10, reserve 5 11, reserve 17 87"),
        wine("blanc", "Blanc de Blancs", "Pierre Péters", 2017, WineColor.WHITE, LabelFamily.CHAMPAGNE, 68.0, "bas 0 3, bas 3 5, large 0 5, reserve 3 83, reserve 20 2"),
        wine("latour", "Château Latour", "Pauillac", 2016, WineColor.RED, LabelFamily.CHATEAU, 640.0, "bas 0 5, bas 1 5, large 0 7, large 0 8, reserve 2 13"),
        wine("tache", "La Tâche", "Domaine de la Romanée-Conti", 2018, WineColor.RED, LabelFamily.BURGUNDY, null, "bas 1 2, bas 2 5, large 0 12, large 1 1, large 1 2", isFavorite = true),
        wine("hune", "Clos Sainte Hune", "Trimbach", 2019, WineColor.WHITE, LabelFamily.ALSACE, 240.0, "bas 1 3, bas 2 1, large 0 14, large 2 1"),
        wine("canon", "Château Canon", "Saint-Émilion", 2018, WineColor.RED, LabelFamily.CHATEAU, null, "bas 2 4, bas 3 4, garage 0 0, large 0 10, large 2 3, large 2 4"),
        wine("krug", "Grande Cuvée", "Krug", 2014, WineColor.WHITE, LabelFamily.CHAMPAGNE, 210.0, "bas 3 0, garage 0 1, large 1 6"),
    )

    /** The first cellar with two wine cases beside its slots, one of a wine that also has bottles in slots. */
    val withCases = wines.mapNotNull { cuvee ->
        val count = mapOf("pavillon" to 6, "bandol" to 11)[cuvee.key] ?: 0
        val slots = cuvee.slots.filter { it.cellarID == "bas" } + List(count) { CuveeSlot("${cuvee.key}-case-$it", "bas", 0, 0, "A", 1, hasSlot = false, price = cuvee.wine.purchasePrice) }
        if (slots.isEmpty()) null else cuvee.copy(slots = slots)
    }

    private fun spirit(key: String, name: String, producer: String, subtype: BeverageSubtype?, from: Int, bottles: Int, price: Double? = null) = CellarCuvee(
        key, Wine("$key-1", name, BeverageType.SPIRIT, subtype = subtype, domain = producer, purchasePrice = price, isInCellar = true),
        List(bottles) { CuveeSlot("$key-${it + 1}", "placard", 0, from + it, "A", from + it + 1, hasSlot = false, price = price) },
    )

    private fun wine(
        key: String, name: String, producer: String, vintage: Int, color: WineColor, family: LabelFamily, price: Double?, slots: String,
        isFavorite: Boolean = false, prices: Map<Int, Double> = emptyMap(),
    ) = CellarCuvee(
        key,
        Wine("$key-1", name, color = color, domain = producer, vintage = vintage, purchasePrice = price, drinkFrom = vintage + 5, drinkUntil = vintage + 15, isFavorite = isFavorite, isInCellar = true, labelFamily = family),
        slots.split(", ").mapIndexed { index, slot ->
            val (cellar, row, col) = slot.split(" ")
            CuveeSlot("$key-${index + 1}", cellar, row.toInt(), col.toInt(), rowLetter(row.toInt()), col.toInt() + 1, price = prices[index] ?: price)
        },
    )

    /** One cellar as a move draws it. */
    fun moveGrid(cellarID: String, cellars: List<CellarSummary> = this.cellars.take(2) + cupboard): MoveGrid {
        val cellar = (this.cellars + cupboard).first { it.id == cellarID }
        val held = (wines + spirits).flatMap { cuvee ->
            val look = MoveBottle.look(cuvee.wine)
            cuvee.slots.filter { it.cellarID == cellarID }.map { it to MoveBottle(it.beverageID, look) }
        }
        return MoveGrid(
            cellars, cellar, if (cellar.isOpen) 0 else cellar.rows, if (cellar.isOpen) 0 else cellar.cols,
            if (cellar.isOpen) emptyMap() else held.associate { (slot, bottle) -> GridSlot(slot.row, slot.col) to bottle }, if (cellar.isOpen) held.map { it.second } else emptyList(),
        )
    }

    /** The first Pavillon Rouge looking for its place in a cellar, or its slot A03 for a bottle. */
    fun move(cellarID: String, isFilling: Boolean = false, cellars: List<CellarSummary> = this.cellars.take(2) + cupboard): MoveContent {
        val grid = moveGrid(cellarID, cellars)
        val focus = if (isFilling) GridSlot(0, 2) else grid.slots.entries.firstOrNull { it.value.look.title == "Pavillon Rouge" }?.key
        val end = focus?.let { MoveRoute.End(MovePlace(cellarID, it)) } ?: MoveRoute.End(MovePlace("bas", GridSlot(0, 0)))
        val open = MoveRoute.End(cellarID)
        return MoveContent(
            cellars, grid.cellar, if (isFilling) MoveRoute.of(open, end, cellars) else MoveRoute.of(end, open, cellars), grid, grid.shownRows(), grid.looseKinds(),
            ringedBottleID = if (isFilling) null else focus?.let { grid.slots[it]?.id }, focus = focus, isFilling = isFilling, target = focus.takeIf { isFilling }, canStore = grid.cellar.isOpen && !isFilling,
        )
    }

    /** A few days of the journal. */
    fun history(cellarID: String? = null): HistoryPage {
        fun move(id: String, name: String, vintage: Int?, color: WineColor?, place: BottlePlace, day: Long, hour: Int, out: Boolean = false, member: String? = null, producer: String? = null): JournalMovement {
            val cellar = if (place is BottlePlace.Slot) cellars[0] else cupboard
            val date = LocalDate.now().minusDays(day).atTime(hour, 0).atZone(ZoneId.systemDefault()).toInstant()
            return JournalMovement(HistoryEvent(!out, date, id, name, BeverageType.WINE, null, color, vintage, place, member, producer), member ?: "me", cellar.id, cellar.name)
        }
        val events = listOf(
            move("1", "Pavillon Rouge", 2015, WineColor.RED, BottlePlace.Slot("A5"), 0, 15, producer = "Château Margaux"),
            move("2", "Les Charmes", 2020, WineColor.WHITE, BottlePlace.Slot("C3"), 0, 13, out = true, member = "Camille"),
            move("3", "Les Charmes", 2020, WineColor.WHITE, BottlePlace.Slot("C4"), 0, 12, out = true, member = "Camille"),
            move("4", "Bandol Rosé", 2023, WineColor.ROSE, BottlePlace.Cellar("Placard"), 0, 10, producer = "Domaine Tempier"),
            move("5", "Château Canon", 2018, WineColor.RED, BottlePlace.Slot("A1"), 1, 21, out = true),
            move("6", "Blanc de Blancs", 2017, WineColor.WHITE, BottlePlace.Slot("A4"), 1, 19, member = "Léa"),
            move("7", "Clos Sainte Hune", 2019, WineColor.WHITE, BottlePlace.Slot("C2"), 1, 16, producer = "Trimbach"),
            move("8", "Châteauneuf-du-Pape Cuvée Réservée", 2015, WineColor.RED, BottlePlace.Cellar("Placard"), 3, 18, out = true),
            move("9", "Châteauneuf-du-Pape Cuvée Réservée", 2015, WineColor.RED, BottlePlace.Cellar("Placard"), 3, 17, out = true),
        )
        return HistoryPage(events.filter { cellarID == null || it.cellarID == cellarID }, false, null)
    }
}
