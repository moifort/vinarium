package com.polyforms.vinarium.features.scan

import com.apollographql.apollo.api.Optional
import com.polyforms.vinarium.graphql.AddCaseMutation
import com.polyforms.vinarium.graphql.AddWineMutation
import com.polyforms.vinarium.graphql.EnrichBeverageQuery
import com.polyforms.vinarium.graphql.IdentifyWineMutation
import com.polyforms.vinarium.graphql.ScanWineMutation
import com.polyforms.vinarium.graphql.type.EnrichBeverageInput
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.asOptional
import com.polyforms.vinarium.shared.platform.jpeg
import java.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString

/** The calls of a scan: reading a label, completing it from the web, adding the bottle. */
interface ScanClient {
    /** Reads a label's photo. The words typed alongside settle what the label does not show. */
    suspend fun scan(jpeg: ByteArray, description: String?): ScanResult

    /** Names a drink from what is typed about it. Same answer, same allowance as a photo. */
    suspend fun identify(description: String): ScanResult
    suspend fun enrich(result: ScanResult, description: String?): BeverageEnrichment

    /** The bottle, its tasting and its recommendation land in one call; a case adds one bottle per bottle it holds. */
    suspend fun add(submission: ScanSubmission): List<AddedBottle>

    companion object {
        val live = object : ScanClient {
            override suspend fun scan(jpeg: ByteArray, description: String?): ScanResult {
                val image = withContext(Dispatchers.Default) { Base64.getEncoder().encodeToString(jpeg) }
                return ScanResult.of(GraphQLClient.perform(ScanWineMutation(image, description.asOptional(), Optional.Present(false)), changesData = false).scanBeverage.scanResultFields)
            }

            override suspend fun identify(description: String) =
                ScanResult.of(GraphQLClient.perform(IdentifyWineMutation(description), changesData = false).identifyBeverage.scanResultFields)

            override suspend fun enrich(result: ScanResult, description: String?): BeverageEnrichment {
                val input = EnrichBeverageInput(
                    alcoholContent = result.alcoholContent.asOptional(), appellation = result.appellation.asOptional(), beverageType = result.beverageType.graphQL,
                    classification = result.classification.asOptional(), color = result.color?.graphQL.asOptional(), country = result.country.asOptional(),
                    cuvee = result.cuvee.asOptional(), description = description.asOptional(), domain = result.domain.asOptional(),
                    grapeVarieties = result.grapeVarieties.ifEmpty { null }.asOptional(), name = result.name, region = result.region.asOptional(),
                    subtype = result.subtype?.graphQL.asOptional(), vintage = result.vintage.asOptional(),
                )
                return BeverageEnrichment.of(GraphQLClient.fetch(EnrichBeverageQuery(input)).enrichBeverage)
            }

            override suspend fun add(submission: ScanSubmission): List<AddedBottle> =
                if (submission.bottles > 1) GraphQLClient.perform(AddCaseMutation(submission.input, submission.bottles)).addCase.map { AddedBottle.of(it.addedBeverageFields) }
                else listOf(AddedBottle.of(GraphQLClient.perform(AddWineMutation(submission.input)).addBeverage.addedBeverageFields))
        }
    }
}
