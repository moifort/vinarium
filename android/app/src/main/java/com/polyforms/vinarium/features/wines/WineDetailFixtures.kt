package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.CuveeSlot
import com.polyforms.vinarium.graphql.type.Consumption
import com.polyforms.vinarium.graphql.type.Place
import com.polyforms.vinarium.graphql.type.Recommendation
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.MovementCellar
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.day
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** Bottles made up for the previews and the captures, on fixed days (`DebugGallery.swift`). */
object WineDetailFixtures {
    private fun day(year: Int, month: Int, day: Int): Instant = LocalDate.of(year, month, day).atTime(19, 0).atZone(ZoneId.systemDefault()).toInstant()
    val now: Instant = day(2026, 12, 15)
    private fun place(slot: String) = BottlePlace.Slot(slot)

    val cellarList = listOf(
        CellarSummary("main", null, isPrimary = true, rows = 6, cols = 8), CellarSummary("lower", "Cave du bas", isPrimary = false, rows = 4, cols = 6),
        CellarSummary("garage", "Garage", isPrimary = false, rows = 3, cols = 6), CellarSummary("reserve", "Grande réserve", isPrimary = false, rows = 26, cols = 100),
    )
    val thread = listOf(
        WineOpinion(false, "Marie", "Garde-le pour un gigot d’agneau, il est superbe.", 5, true, day(2025, 3, 3)),
        WineOpinion(false, "Paul", null, 4, false, day(2025, 3, 20)),
        WineOpinion(true, null, "Acheté chez Lavinia pour les 40 ans de Paul. À carafer deux heures avant.", 4, true, day(2026, 12, 14)),
    )

    private fun slot(cellar: String, row: Int, col: Int) = CuveeSlot("debug-$cellar-$row-$col", cellar, row, col, ('A' + row).toString(), col + 1, true)
    private val reserveSlots = listOf(slot("reserve", 2, 7), slot("reserve", 2, 8), slot("reserve", 2, 9), slot("reserve", 12, 62), slot("reserve", 12, 63), slot("reserve", 23, 91))

    fun wine(isBare: Boolean = false, slots: List<CuveeSlot> = emptyList()): WineDetail {
        val (lower, garage) = MovementCellar("lower", "Cave du bas") to MovementCellar("garage", "Garage")
        return WineDetail(
            id = "debug-complete", name = "Pavillon Rouge du Château Margaux", color = WineColor.RED, domain = "Château Margaux", vintage = 2015,
            appellation = "Margaux", cuvee = "Pavillon Rouge", region = "Bordeaux", country = "France", grapeVarieties = listOf("Cabernet Sauvignon", "Merlot"),
            alcoholContent = 13.5, classification = "Premier Grand Cru Classé", purchasePrice = 250.0, purchaseDate = day(2026, 9, 12), drinkFrom = 2025, drinkUntil = 2040,
            giftedBy = if (isBare) null else "Julien", createdAt = day(2026, 9, 12),
            cellar = if (slots.isNotEmpty() && slots.all { it.cellarID == "reserve" }) WineDetail.Place("C", 8, day(2026, 10, 4), "reserve", 2, 7)
            else WineDetail.Place("A", 1, day(2026, 10, 4), "lower", 0, 0),
            consumption = WineDetail.Consumption(rating = 4, isFavorite = true),
            recommendation = if (isBare) null else WineDetail.Recommendation("Marie", "Le second vin de Margaux, à attendre encore cinq ans."),
            latitude = 45.0436, longitude = -0.6731, placeName = "Margaux, France",
            attachments = listOf(
                BeverageAttachment("label", true, "Étiquette", "image/jpeg", 51_511, "", day(2026, 10, 4)),
                BeverageAttachment("invoice", false, "facture.pdf", "application/pdf", 88_000, "", day(2026, 10, 4)),
            ),
            moves = listOf(
                WineDetail.Move(true, day(2026, 11, 2), place("A1"), "Marie", lower), WineDetail.Move(false, day(2026, 11, 2), place("B3"), "Marie", garage),
                WineDetail.Move(true, day(2026, 10, 4), place("B3"), null, garage),
            ),
            opinions = thread, cuveeSlots = slots,
        )
    }

    private fun content(wine: WineDetail) = WineDetailContent.of(wine, cellarList, now = now)
    val complete by lazy { content(wine()) }
    val cellars by lazy { content(wine(slots = listOf(slot("lower", 0, 0), slot("lower", 0, 4), slot("garage", 0, 5)) + reserveSlots)) }
    val reserve by lazy { content(wine(slots = reserveSlots)) }
    val shared by lazy { complete.copy(canEdit = false) }
    val priced by lazy { content(wine(isBare = true)).copy(priceTrend = PriceTrend.sample(24.0, 34.0)) }
    val bare by lazy { content(wine(isBare = true).copy(latitude = null, longitude = null, placeName = null)) }
    val unplaced by lazy { bare.copy(priceTrend = PriceTrend.sample(24.0, 34.0)) }

    /** A bottle taken out and drunk, with a drinking window on record. */
    fun tastedWine(contacts: List<String>) =
        wine().copy(
            id = "debug-tasted", name = "Pavillon Rouge", classification = null, giftedBy = null, cellar = null, latitude = null, longitude = null, placeName = null,
            consumption = WineDetail.Consumption(day(2026, 11, 8), 4, "Très belle tension, tanins fondus.", contacts),
            recommendation = WineDetail.Recommendation("Marie", "Garde-le pour un gigot d'agneau, il est superbe."), attachments = emptyList(), opinions = emptyList(),
            moves = listOf(WineDetail.Move(false, day(2026, 11, 8), place("A1")), WineDetail.Move(true, day(2026, 10, 4), place("A1"))),
        )

    fun tasted(contacts: List<String>) = content(tastedWine(contacts))

    /** A cellar without slots: the bottle lies in a pile. */
    val cupboard by lazy {
        WineDetailContent.of(
        wine().copy(cellar = WineDetail.Place("", 0, day(2026, 10, 4), "cupboard", hasSlot = false), moves = emptyList()),
        cellarList + CellarSummary("cupboard", "Placard", isPrimary = false, isOpen = true), now = now,
        )
    }

    /** A wine from abroad, its country written in its own language. */
    val foreign by lazy {
        WineDetailContent.opening(
        WinePreview(
            WineDetail(
                "debug-foreign", "Wehlener Sonnenuhr", color = WineColor.WHITE, domain = "Weingut Dr. Loosen", vintage = 2021, appellation = "Mosel", region = "Mosel",
                country = "Deutschland", labelFamily = LabelFamily.GERMANY, cellar = WineDetail.Place("A", 1), consumption = WineDetail.Consumption(rating = 4),
            ),
            hasFacts = false,
        ),
        emptyList(), isLoading = true,
    ).copy(phase = WineDetailContent.Phase.LOADED)
    }

    /** A bottle received, tasted, recommended, then given away: every section of the form shows. */
    val fields = WineEditFields(
        name = "Château Margaux", producer = "Château Margaux", cuvee = "Pavillon Rouge", vintage = "2018", appellation = "Margaux", region = "Bordeaux", country = "France",
        classification = "Premier Grand Cru Classé", grapeVarieties = "Cabernet Sauvignon, Merlot", purchasePrice = "350", purchaseDate = now, drinkFrom = "2025", drinkUntil = "2045",
        giftedBy = "Jean-Claude Mottet", notes = "Superbe millésime", alcoholContent = "13.5", gift = GiftDraft(date = now),
        tasting = TastingDraft(4, now, listOf(TastingCompanion("Jean Dupont")), "Tanins souples"), recommendation = RecommendationDraft("Marie Martin", "Un classique"),
    )
}
