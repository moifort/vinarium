package com.polyforms.vinarium.features.dashboard

import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.dashboard.DashboardCellar.BottleGroup
import com.polyforms.vinarium.features.wines.WineDetailCache
import com.polyforms.vinarium.graphql.DashboardQuery
import com.polyforms.vinarium.graphql.fragment.DashboardShelfWine
import com.polyforms.vinarium.graphql.type.CellarLayout
import com.polyforms.vinarium.graphql.type.JournalEventType
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.MovementCellar
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelTraits
import com.polyforms.vinarium.shared.parseDate

/** How many cards the carousel holds, the dots staying readable, and how many moves the home lists. */
private const val CARD_COUNT = 6
private const val MOVE_COUNT = 3

/** The home in one request (`DashboardAPI.swift`). */
fun interface DashboardClient {
    suspend fun data(): DashboardData

    companion object {
        val live = DashboardClient {
            val answer = GraphQLClient.fetch(DashboardQuery())
            // A wine's page opened from the home knows every cellar's name and grid on its first frame.
            WineDetailCache.updateCellars(answer.cellars.mapIndexed { index, it -> CellarSummary(it.id, it.name, isPrimary = index == 0, isOpen = it.layout == CellarLayout.OPEN, it.rows, it.cols) })
            home(answer)
        }
    }
}

internal fun home(answer: DashboardQuery.Data): DashboardData {
    val dashboard = answer.dashboard
    val cellars = answer.cellars
    val cellarIDs = cellars.map { it.id }

    // A bottle without a cellar's id can only be placed when there is one choice.
    fun cellar(id: String?) = cellars.firstOrNull { it.id == id } ?: cellars.singleOrNull()
    fun shelfWine(wine: DashboardShelfWine): DashboardWine {
        val cellar = cellar(wine.cellarId)
        return DashboardWine(
            wine.id, wine.name, BeverageType.of(wine.beverageType), wine.subtype?.let(BeverageSubtype::of), wine.producer, wine.color?.let(WineColor::of), wine.vintage,
            wine.estimatedPrice, wine.isFavorite, parseDate(wine.tastingDate), wine.rating?.toInt(), LabelFamily.of(wine.labelFamily.rawValue), LabelTraits.of(wine.labelTraits?.labelTraitsFields),
            wine.appellation, wine.region, wine.country, wine.classification, wine.position, wine.hasSlot ?: true, cellar?.id, cellar?.name, drinkUntil = wine.drinkUntil, stock = wine.stock,
        )
    }

    val ready = dashboard.readyToDrink.map { wine ->
        val cellar = cellar(wine.cellarId)
        DashboardWine(
            wine.id, wine.name, BeverageType.of(wine.beverageType), wine.subtype?.let(BeverageSubtype::of), wine.producer, wine.color?.let(WineColor::of), wine.vintage,
            wine.estimatedPrice, wine.isFavorite, null, null, LabelFamily.of(wine.labelFamily.rawValue), LabelTraits.of(wine.labelTraits?.labelTraitsFields),
            wine.appellation, wine.region, wine.country, wine.classification, wine.position, wine.hasSlot, cellar?.id, cellar?.name, cellar?.rows, cellar?.cols, cellars.size > 1,
            wine.urgent, wine.drinkUntil, wine.stock,
        )
    }
    val statistics = dashboard.cellarStatistics.associateBy { it.cellarId }
    return DashboardData(
        dashboard.bottleCount, dashboard.readyToDrinkCount, dashboard.favoriteCount, dashboard.totalValue,
        cellars.mapNotNull { cellar ->
            val stats = statistics[cellar.id] ?: return@mapNotNull null
            val isOpen = cellar.layout == CellarLayout.OPEN
            DashboardCellar(
                cellar.id, cellar.name, isOpen,
                DashboardCellar.Inventory(
                    if (isOpen) 0 else cellar.rows * cellar.cols, if (isOpen) 0 else stats.occupied, if (isOpen) stats.occupied else 0,
                    mapOf(
                        BottleGroup.RED to stats.red, BottleGroup.WHITE to stats.white, BottleGroup.ROSE to stats.rose, BottleGroup.SPARKLING to stats.sparkling,
                        BottleGroup.UNCLASSIFIED to stats.unclassified, BottleGroup.SPIRITS to stats.spirits, BottleGroup.BEERS to stats.beers, BottleGroup.OTHERS to stats.others,
                    ),
                    (stats.spiritTypes.map { it.subtype to it.count } + stats.beerTypes.map { it.subtype to it.count })
                        .mapNotNull { (subtype, count) -> BeverageSubtype.of(subtype)?.let { it to count } }.groupingBy { it.first }.fold(0) { sum, it -> sum + it.second },
                    stats.vintages.associate { it.year to it.count }, parseDate(stats.lastAddedAt),
                ),
                if (cellar.isConfigured || isOpen) null else DashboardCellar.Setup(cellar.id, cellar.rows, cellar.cols, cellar.zones),
            )
        },
        ready.sortedByDescending { it.urgent }.take(CARD_COUNT),
        dashboard.recentTastings.map { shelfWine(it.dashboardShelfWine) },
        dashboard.history.asSequence().mapNotNull { event(it, cellarIDs) }.take(MOVE_COUNT).toList(),
        dashboard.favorites.map { shelfWine(it.dashboardShelfWine) },
    )
}

/** Null for a scan: nothing moved. */
private fun event(move: DashboardQuery.History, cellarIDs: List<String>): HistoryEvent? {
    val isEntry = when (move.type) {
        JournalEventType.IN -> true
        JournalEventType.OUT -> false
        else -> return null
    }
    val place = BottlePlace.journal(move.position, move.hasSlot, move.cellarName)
    return HistoryEvent(
        isEntry, parseDate(move.date) ?: return null, move.beverageId, move.beverageName, BeverageType.of(move.wineBeverageType), move.wineSubtype?.let(BeverageSubtype::of),
        move.wineColor?.let(WineColor::of), move.wineVintage, place, if (move.actor.isMine) null else move.actor.displayName, move.beverageProducer,
        LabelFamily.of(move.wineLabelFamily.rawValue), LabelTraits.of(move.wineLabelTraits?.labelTraitsFields), move.winePrice,
        MovementCellar.of(move.cellarId, move.cellarName)?.shown(place, cellarIDs),
    )
}
