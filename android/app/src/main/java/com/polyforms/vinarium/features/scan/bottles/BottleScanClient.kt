package com.polyforms.vinarium.features.scan.bottles

import com.polyforms.vinarium.features.cellar.CellarClient
import com.polyforms.vinarium.features.cellar.Destination
import com.polyforms.vinarium.features.scan.AddedBottle
import com.polyforms.vinarium.features.scan.ScanResult
import com.polyforms.vinarium.graphql.AddDetectedBeveragesMutation
import com.polyforms.vinarium.graphql.DetectBottlesMutation
import com.polyforms.vinarium.graphql.type.KeptWineInput
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.asOptional
import com.polyforms.vinarium.shared.platform.jpeg
import java.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString

/** The calls of a photo of several bottles: reading it, adding the bottles kept, then placing them. */
interface BottleScanClient {
    /** Refused with `PREMIUM_REQUIRED`, `QUOTA_EXHAUSTED` or `DAILY_LIMIT_REACHED`. */
    suspend fun detect(jpeg: ByteArray): List<DetectedWine>

    /** Writes the wines kept, one bottle each, in the order sent. */
    suspend fun add(wines: List<DetectedWine>): List<AddedBottle>

    /** The slots of a cellar, the primary one when `cellarID` is null; null when that cellar is gone. */
    suspend fun plan(cellarID: String?): CellarSlots?

    /** Puts a bottle in a cellar, or moves one that already stands in one. */
    suspend fun place(bottleID: String, spot: Destination, isMove: Boolean)

    companion object {
        val live = object : BottleScanClient {
            override suspend fun detect(jpeg: ByteArray): List<DetectedWine> {
                val image = withContext(Dispatchers.Default) { Base64.getEncoder().encodeToString(jpeg) }
                // A proposal: nothing reaches the cellar before the add.
                return GraphQLClient.perform(DetectBottlesMutation(image), changesData = false).detectBottles
                    .mapIndexed { index, wine -> DetectedWine(index, ScanResult.of(wine.label.scanResultFields), wine.count, wine.inCellar, wine.cases) }
            }

            override suspend fun add(wines: List<DetectedWine>): List<AddedBottle> =
                GraphQLClient.perform(AddDetectedBeveragesMutation(wines.map(::input))).addDetectedBeverages.map { bottle ->
                    val details = bottle.details?.onWineDetails
                    AddedBottle(bottle.id, bottle.name, BeverageType.of(bottle.beverageType), details?.color?.let(WineColor::of), details?.vintage)
                }

            override suspend fun plan(cellarID: String?): CellarSlots? = try {
                val grid = CellarClient.live.grid(withSuggestion = false, cellarID)
                CellarSlots(grid.cellars, grid.isOpen, grid.rows, grid.cols, grid.bottles.filter { it.hasSlot }.map { it.position }.toSet())
            } catch (failure: ApiError.Domain) {
                if (failure.code == "NOT_FOUND" && cellarID != null) null else throw failure
            }

            override suspend fun place(bottleID: String, spot: Destination, isMove: Boolean) =
                if (isMove) CellarClient.live.move(bottleID, spot) else CellarClient.live.place(bottleID, spot)

            private fun input(wine: DetectedWine): KeptWineInput {
                val label = wine.label
                return KeptWineInput(
                    alcoholContent = label.alcoholContent.asOptional(), appellation = label.appellation.asOptional(), beverageType = label.beverageType.graphQL,
                    classification = label.classification.asOptional(), color = label.color?.graphQL.asOptional(), count = wine.count, country = label.country.asOptional(),
                    cuvee = label.cuvee.asOptional(), domain = label.domain.asOptional(), grapeVarieties = label.grapeVarieties.ifEmpty { null }.asOptional(),
                    labelTraits = label.labelTraits?.graphQLInput.asOptional(), name = label.name.trim(), region = label.region.asOptional(),
                    subtype = label.subtype?.graphQL.asOptional(), vintage = label.vintage.asOptional(),
                )
            }
        }
    }
}
