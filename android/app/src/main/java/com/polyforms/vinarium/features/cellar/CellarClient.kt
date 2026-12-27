package com.polyforms.vinarium.features.cellar

import com.apollographql.apollo.api.Optional
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.graphql.CellarCuveesQuery
import com.polyforms.vinarium.graphql.CellarGridQuery
import com.polyforms.vinarium.graphql.CellarHistoryQuery
import com.polyforms.vinarium.graphql.CellarOverviewQuery
import com.polyforms.vinarium.graphql.CellarsQuery
import com.polyforms.vinarium.graphql.CreateCellarMutation
import com.polyforms.vinarium.graphql.DeleteCellarMutation
import com.polyforms.vinarium.graphql.MoveBottleMutation
import com.polyforms.vinarium.graphql.PlaceBottleMutation
import com.polyforms.vinarium.graphql.RenameCellarMutation
import com.polyforms.vinarium.graphql.fragment.CellarCuveeFields
import com.polyforms.vinarium.graphql.fragment.CellarWineFields
import com.polyforms.vinarium.graphql.type.CellarLayout
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.asOptional
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelTraits

/** The cellar refusals a person can meet, in their words rather than the server's. */
class CellarRefusal(message: String, val needsPremium: Boolean = false) : Exception(message)

/** Where a bottle is put. */
sealed interface Destination {
    val cellarID: String?

    /** A slot named the way the app shows it: row "A", column 1. Without a cellar, the primary one or the bottle's own. */
    data class Slot(val rowLabel: String, val colLabel: Int, override val cellarID: String?) : Destination

    /** A cellar without slots. */
    data class Open(override val cellarID: String) : Destination

    /** Beside the slots of a cellar that has some, as a case set down whole. */
    data class BesideSlots(override val cellarID: String) : Destination
}

interface CellarClient {
    /** The household's cellars, the primary first. */
    suspend fun cellars(): List<CellarSummary>

    /** A new cellar; without a size, a place without slots. */
    suspend fun create(name: String, size: CellarSize?): CellarSummary
    suspend fun rename(id: String, name: String): CellarSummary

    /** Deletes an empty cellar; refused while a bottle stands in it. */
    suspend fun delete(id: String)

    /** Every cellar when `cellarID` is null. */
    suspend fun overview(limit: Int, cellarID: String?): CellarOverview

    /** The page of wines following the one keyed `after`. */
    suspend fun cuvees(limit: Int, after: String?, cellarID: String?): CuveesPage

    /** Every bottle of a cellar (the primary one when `cellarID` is null) with the grid size, and the suggested free slot when placing a bottle. */
    suspend fun grid(withSuggestion: Boolean, cellarID: String?): CellarGrid
    suspend fun place(bottleID: String, to: Destination)
    suspend fun move(bottleID: String, to: Destination)

    /** A page of the journal, newest first; every cellar's when `cellarID` is null. */
    suspend fun history(limit: Int, after: String?, cellarID: String?): HistoryPage

    companion object {
        val live = object : CellarClient {
            override suspend fun cellars() =
                GraphQLClient.fetch(CellarsQuery()).cellars.map { CellarSummary.of(it.cellarFields) }

            override suspend fun create(name: String, size: CellarSize?) = translatingRefusals {
                val layout = if (size == null) CellarLayout.OPEN else CellarLayout.GRID
                CellarSummary.of(
                    GraphQLClient.perform(CreateCellarMutation(name, Optional.Present(layout), size?.rows.asOptional(), size?.cols.asOptional(), size?.zones.asOptional())).createCellar.cellarFields,
                )
            }

            override suspend fun rename(id: String, name: String) =
                CellarSummary.of(GraphQLClient.perform(RenameCellarMutation(id = id, name = name)).renameCellar.cellarFields)

            override suspend fun delete(id: String) {
                translatingRefusals { GraphQLClient.perform(DeleteCellarMutation(id = id)) }
            }

            override suspend fun overview(limit: Int, cellarID: String?): CellarOverview {
                val data = GraphQLClient.fetch(CellarOverviewQuery(Optional.Present(limit), cellarID.asOptional()))
                return CellarOverview(data.cellars.map { CellarSummary.of(it.cellarFields) }, CuveesPage(data.cellarCuvees.items.map { cuvee(it.cellarCuveeFields) }, data.cellarCuvees.hasMore))
            }

            override suspend fun cuvees(limit: Int, after: String?, cellarID: String?): CuveesPage {
                val page = GraphQLClient.fetch(CellarCuveesQuery(Optional.Present(limit), after.asOptional(), cellarID.asOptional())).cellarCuvees
                return CuveesPage(page.items.map { cuvee(it.cellarCuveeFields) }, page.hasMore)
            }

            override suspend fun grid(withSuggestion: Boolean, cellarID: String?): CellarGrid {
                val data = GraphQLClient.fetch(CellarGridQuery(withSuggestion, cellarID.asOptional()))
                val cellars = data.cellars.map { CellarSummary.of(it.cellarFields) }
                val shown = cellars.firstOrNull { it.id == cellarID } ?: cellars.firstOrNull { it.isPrimary }
                return CellarGrid(
                    cellars,
                    data.cellarBottles.items.map { item ->
                        val bottle = item.cellarBottleFields
                        CellarBottle(wine(bottle.wine.cellarWineFields).copy(id = bottle.beverageId), bottle.cellarId, bottle.rowLabel, bottle.colLabel, bottle.hasSlot)
                    },
                    data.cellarInfo.rows, data.cellarInfo.cols,
                    data.suggestCellarPosition?.let { "${it.rowLabel}${it.colLabel}" },
                    isOpen = shown?.isOpen == true,
                )
            }

            override suspend fun place(bottleID: String, to: Destination) {
                GraphQLClient.perform(PlaceBottleMutation(bottleID, to.row, to.col, to.cellarID.asOptional(), to.slotless))
            }

            override suspend fun move(bottleID: String, to: Destination) {
                GraphQLClient.perform(MoveBottleMutation(bottleID, to.row, to.col, to.cellarID.asOptional(), to.slotless))
            }

            override suspend fun history(limit: Int, after: String?, cellarID: String?): HistoryPage {
                val page = GraphQLClient.fetch(CellarHistoryQuery(Optional.Present(limit), after.asOptional(), cellarID.asOptional())).journalEvents
                return HistoryPage(page.items.mapNotNull(::movement), page.hasMore, page.endCursor)
            }
        }

        /** Named by its id: the journal keeps the name the cellar had that day. */
        private fun movement(item: CellarHistoryQuery.Item): JournalMovement? {
            val fields = item.journalEventFields
            return HistoryEvent.of(fields)?.let { JournalMovement(it, fields.actor.userId, item.cellarId, fields.cellarName) }
        }

        // Both axes are labelled for reading and stored from 0: "A" is row 0, column 1 is column 0.
        private val Destination.row: Optional<Int?> get() = if (this is Destination.Slot) Optional.Present(maxOf(0, (rowLabel.firstOrNull() ?: 'A') - 'A')) else Optional.Absent
        private val Destination.col: Optional<Int?> get() = if (this is Destination.Slot) Optional.Present(maxOf(0, colLabel - 1)) else Optional.Absent
        private val Destination.slotless: Optional<Boolean?> get() = if (this is Destination.BesideSlots) Optional.Present(true) else Optional.Absent

        private fun cuvee(fields: CellarCuveeFields): CellarCuvee {
            val wine = wine(fields.wine.cellarWineFields)
            return CellarCuvee(
                fields.key, wine,
                fields.slots.map { CuveeSlot(it.beverageId, it.cellarId, it.row, it.col, it.rowLabel, it.colLabel, it.hasSlot, if (wine.beverageType.showsPrice) it.price else null) },
            )
        }

        private fun wine(w: CellarWineFields): Wine {
            val details = w.details?.onWineDetails
            val type = BeverageType.of(w.beverageType)
            return Wine(
                id = w.id, name = w.name, beverageType = type, color = details?.color?.let(WineColor::of), subtype = w.subtype?.let(BeverageSubtype::of),
                domain = w.producer, vintage = details?.vintage, appellation = details?.appellation, region = w.region, country = w.country,
                classification = details?.classification, purchasePrice = if (type.showsPrice) w.purchase?.price else null,
                drinkFrom = details?.drinkWindow?.from, drinkUntil = details?.drinkWindow?.until, isFavorite = w.consumption?.favorite ?: false, isInCellar = true,
                labelFamily = LabelFamily.of(w.labelFamily.rawValue), labelTraits = LabelTraits.of(w.labelTraits?.labelTraitsFields),
            )
        }

        private inline fun <T> translatingRefusals(operation: () -> T): T = try {
            operation()
        } catch (refusal: ApiError.Domain) {
            throw when (refusal.code) {
                "PREMIUM_REQUIRED" -> CellarRefusal(L("Plusieurs caves sont réservées à Vinarium Premium."), needsPremium = true)
                "TOO_MANY_CELLARS" -> CellarRefusal(L("Un foyer compte au plus dix caves."))
                "CELLAR_NOT_EMPTY" -> CellarRefusal(L("Une cave ne peut être supprimée qu'une fois vide."))
                else -> refusal
            }
        }
    }
}

data class CellarSize(val rows: Int, val cols: Int, val zones: Int)
