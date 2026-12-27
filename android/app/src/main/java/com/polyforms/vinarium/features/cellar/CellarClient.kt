package com.polyforms.vinarium.features.cellar

import com.polyforms.vinarium.graphql.CellarsQuery
import com.polyforms.vinarium.graphql.DeleteCellarMutation
import com.polyforms.vinarium.graphql.RenameCellarMutation
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.L

/** The cellar refusals a person can meet, in their words rather than the server's. */
class CellarRefusal(message: String) : Exception(message)

interface CellarClient {
    /** The household's cellars, the primary first. */
    suspend fun cellars(): List<CellarSummary>
    suspend fun rename(id: String, name: String): CellarSummary

    /** Deletes an empty cellar; refused while a bottle stands in it. */
    suspend fun delete(id: String)

    companion object {
        val live = object : CellarClient {
            override suspend fun cellars() =
                GraphQLClient.fetch(CellarsQuery()).cellars.map { CellarSummary.of(it.cellarFields) }

            override suspend fun rename(id: String, name: String) =
                CellarSummary.of(GraphQLClient.perform(RenameCellarMutation(id = id, name = name)).renameCellar.cellarFields)

            override suspend fun delete(id: String) {
                translatingRefusals { GraphQLClient.perform(DeleteCellarMutation(id = id)) }
            }
        }

        private inline fun <T> translatingRefusals(operation: () -> T): T = try {
            operation()
        } catch (refusal: ApiError.Domain) {
            throw when (refusal.code) {
                "PREMIUM_REQUIRED" -> CellarRefusal(L("Plusieurs caves sont réservées à Vinarium Premium."))
                "TOO_MANY_CELLARS" -> CellarRefusal(L("Un foyer compte au plus dix caves."))
                "CELLAR_NOT_EMPTY" -> CellarRefusal(L("Une cave ne peut être supprimée qu'une fois vide."))
                else -> refusal
            }
        }
    }
}
