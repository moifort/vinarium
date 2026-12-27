package com.polyforms.vinarium.features.dashboard

import com.polyforms.vinarium.features.dashboard.DashboardCellar.BottleGroup
import com.polyforms.vinarium.features.dashboard.DashboardCellar.Inventory
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.MovementCellar
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelFamily
import java.time.Instant
import java.time.temporal.ChronoUnit

/** The home's sample, the same as iOS's own (`DashboardFixtures.swift`). */
object DashboardFixtures {
    private val today: Instant get() = Instant.now()
    private fun ago(days: Long) = today.minus(days, ChronoUnit.DAYS)
    private fun groups(vararg counts: Pair<BottleGroup, Int>) = mapOf(*counts)

    val cellars = listOf(
        DashboardCellar(
            "main", null,
            inventory = Inventory(
                30, 13, bottles = groups(BottleGroup.RED to 7, BottleGroup.WHITE to 3, BottleGroup.ROSE to 2, BottleGroup.SPARKLING to 1),
                vintages = mapOf(2015 to 2, 2017 to 1, 2019 to 1, 2020 to 4, 2021 to 2, 2022 to 1, 2023 to 2),
            ),
        ),
        DashboardCellar(
            "garage", "Cave du garage",
            inventory = Inventory(12, 5, bottles = groups(BottleGroup.RED to 3, BottleGroup.WHITE to 2), vintages = mapOf(2016 to 1, 2019 to 1, 2020 to 1, 2021 to 1, 2023 to 1)),
        ),
    )

    private val pavillon = DashboardWine(
        "w1", "Pavillon Rouge", producer = "Château Margaux", color = WineColor.RED, vintage = 2015, isFavorite = true, labelFamily = LabelFamily.CHATEAU, appellation = "Margaux", region = "Bordeaux",
        country = "France", position = "B4", cellarRows = 5, cellarCols = 6, drinkUntil = 2034, stock = 3, estimatedPrice = 145.0,
    )
    private val charmes = DashboardWine(
        "w2", "Les Charmes", producer = "Domaine Roulot", color = WineColor.WHITE, vintage = 2020, isFavorite = true, labelFamily = LabelFamily.BURGUNDY, appellation = "Meursault", region = "Bourgogne",
        country = "France", position = "C3", cellarRows = 5, cellarCols = 6, drinkUntil = 2030, stock = 2, estimatedPrice = 89.0,
    )
    private val bandol = DashboardWine(
        "w4", "Bandol Rosé", producer = "Domaine Tempier", color = WineColor.ROSE, vintage = 2023, labelFamily = LabelFamily.PROVENCE, appellation = "Bandol", region = "Provence", country = "France",
        position = "B1", cellarRows = 5, cellarCols = 6, urgent = true, drinkUntil = 2027, stock = 2,
    )
    private val sonnenuhr = DashboardWine(
        "w6", "Wehlener Sonnenuhr", producer = "Weingut Dr. Loosen", color = WineColor.WHITE, vintage = 2021, labelFamily = LabelFamily.GERMANY, appellation = "Mosel", region = "Mosel",
        country = "Deutschland", position = "F10", cellarName = "Cave du garage", cellarRows = 8, cellarCols = 12, hasMultipleCellars = true, drinkUntil = 2035, stock = 1,
    )
    private val blancs = DashboardWine(
        "w3", "Blanc de Blancs", subtype = BeverageSubtype.SPARKLING, producer = "Pierre Péters", color = WineColor.WHITE, vintage = 2017, isFavorite = true, labelFamily = LabelFamily.CHAMPAGNE,
        position = "E1", estimatedPrice = 68.0,
    )
    private val latour = DashboardWine(
        "w5", "Château Latour", producer = "Château Latour", color = WineColor.RED, vintage = 2016, labelFamily = LabelFamily.CHATEAU, appellation = "Pauillac", position = "A1", estimatedPrice = 720.0,
    )
    private val nikka = DashboardWine(
        "nikka", "Nikka From The Barrel", BeverageType.SPIRIT, BeverageSubtype.WHISKY, "Nikka", country = "Japon", position = "A1", hasSlot = false, cellarName = "Placard", hasMultipleCellars = true, stock = 2,
    )

    private fun move(wine: DashboardWine, date: Instant, place: BottlePlace, cellar: MovementCellar?, isEntry: Boolean = true, member: String? = null) =
        HistoryEvent(isEntry, date, wine.id, wine.name, wine.beverageType, wine.subtype, wine.color, wine.vintage, place, member, wine.producer, wine.labelFamily, cellar = cellar)

    private fun moves(main: MovementCellar?, other: MovementCellar?) = listOf(
        move(latour.copy(id = "w7", name = "Château Canon", vintage = 2018, producer = "Château Canon"), today, BottlePlace.Slot("B3"), main),
        move(charmes, today, BottlePlace.Slot("A2"), main, isEntry = false, member = "Camille"),
        move(blancs, ago(1), BottlePlace.Slot("C4"), other, member = "Louise"),
    )

    val home: DashboardData
        get() = DashboardData(
            18, 5, 4, 2434.0, cellars, listOf(pavillon, charmes, bandol, sonnenuhr),
            listOf(charmes.copy(tastingDate = today, rating = 5), bandol.copy(tastingDate = ago(3), rating = 4), blancs.copy(tastingDate = ago(10)), sonnenuhr.copy(tastingDate = ago(20))),
            moves(MovementCellar("main", L("Cave principale")), MovementCellar("garage", "Cave du garage")),
            listOf(charmes, latour, pavillon, blancs),
        )

    /** A household with one cellar, holding what is given. */
    private fun single(inventory: Inventory, setup: DashboardCellar.Setup? = null) = home.copy(
        bottleCount = inventory.occupied, totalValue = 1850.0, cellars = listOf(DashboardCellar("main", null, inventory = inventory, pendingSetup = setup)),
        featured = home.featured.take(3), recent = moves(null, null),
    )

    val singleCellar get() = single(cellars[0].inventory)
    val large
        get() = single(
            Inventory(
                1440, 1248, bottles = groups(BottleGroup.RED to 706, BottleGroup.WHITE to 322, BottleGroup.ROSE to 145, BottleGroup.SPARKLING to 75),
                vintages = mapOf(2015 to 41, 2016 to 75, 2017 to 92, 2018 to 125, 2019 to 216, 2020 to 280, 2021 to 185, 2022 to 158, 2023 to 76),
            ),
        )
    val unconfigured
        get() = single(
            Inventory(
                48, 38, bottles = groups(BottleGroup.RED to 17, BottleGroup.WHITE to 15, BottleGroup.ROSE to 1, BottleGroup.SPARKLING to 5),
                vintages = mapOf(2011 to 2, 2012 to 1, 2013 to 2, 2015 to 6, 2016 to 10, 2017 to 5, 2018 to 3, 2019 to 6, 2020 to 3),
            ),
            DashboardCellar.Setup("main", 6, 8, 1),
        )

    /** Cellars of every size and kind, and nothing else on the page. */
    val mixed = DashboardData(
        10006,
        cellars = listOf(
            DashboardCellar("large", null, inventory = Inventory(10000, 9999, bottles = groups(BottleGroup.RED to 9500, BottleGroup.UNCLASSIFIED to 1), vintages = mapOf(1945 to 1, 2018 to 9200, 2022 to 299))),
            DashboardCellar("empty", "Cave vide", inventory = Inventory(1)),
            DashboardCellar("beer", "Bières", inventory = Inventory(6, 6, bottles = groups(BottleGroup.BEERS to 6), lastAddedAt = Instant.parse("2026-12-12T12:00:00Z"))),
            DashboardCellar("single", "La petite cave de la maison de campagne", inventory = Inventory(1, 1, bottles = groups(BottleGroup.WHITE to 1), vintages = mapOf(2019 to 1))),
        ),
    )

    /** A spirit of a cupboard without slots, alone on the page's tiles. */
    val cupboard
        get() = home.copy(
            bottleCount = 12,
            cellars = listOf(
                DashboardCellar(
                    "placard", "Placard", true,
                    Inventory(
                        slotless = 12, bottles = groups(BottleGroup.SPIRITS to 9, BottleGroup.BEERS to 2, BottleGroup.OTHERS to 1),
                        kinds = mapOf(BeverageSubtype.WHISKY to 4, BeverageSubtype.RUM to 2, BeverageSubtype.GIN to 2), lastAddedAt = Instant.parse("2026-12-12T12:00:00Z"),
                    ),
                ),
            ),
            featured = listOf(nikka) + home.featured.take(2),
            recent = listOf(move(nikka, today, BottlePlace.Cellar("Placard"), MovementCellar("placard", "Placard"))) + listOf(9L, 34L).mapIndexed { index, days -> home.recent[index].copy(date = ago(days)) },
        )
    val empty = DashboardData(cellars = listOf(DashboardCellar("main", null, inventory = Inventory(30))))
}
