package com.polyforms.vinarium.features.cellar

/** A cellar server that answers nothing: each test overrides what it asks. */
open class CellarClientStub : CellarClient {
    override suspend fun cellars(): List<CellarSummary> = error("unused")
    override suspend fun create(name: String, size: CellarSize?): CellarSummary = error("unused")
    override suspend fun rename(id: String, name: String): CellarSummary = error("unused")
    override suspend fun delete(id: String): Unit = error("unused")
    override suspend fun overview(limit: Int, cellarID: String?): CellarOverview = error("unused")
    override suspend fun cuvees(limit: Int, after: String?, cellarID: String?): CuveesPage = error("unused")
    override suspend fun grid(withSuggestion: Boolean, cellarID: String?): CellarGrid = error("unused")
    override suspend fun place(bottleID: String, to: Destination): Unit = error("unused")
    override suspend fun move(bottleID: String, to: Destination): Unit = error("unused")
    override suspend fun history(limit: Int, after: String?, cellarID: String?): HistoryPage = error("unused")
}
