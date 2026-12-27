package com.polyforms.vinarium.features.settings

import com.polyforms.vinarium.graphql.ChangelogQuery
import com.polyforms.vinarium.graphql.DeleteAccountMutation
import com.polyforms.vinarium.graphql.ExportDataQuery
import com.polyforms.vinarium.graphql.ImportDataMutation
import com.polyforms.vinarium.graphql.MeQuery
import com.polyforms.vinarium.graphql.ReconfigureCellarMutation
import com.polyforms.vinarium.graphql.SharingSettingsQuery
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.asOptional
import java.time.OffsetDateTime
import kotlinx.coroutines.flow.map

interface SettingsClient {
    suspend fun firstName(): String?
    suspend fun sharing(): SharingSummary
    suspend fun changelog(): List<ChangelogVersion>

    /** Resizes a cellar, the primary one when `cellarId` is null. */
    suspend fun reconfigure(rows: Int, cols: Int, zones: Int, cellarId: String?): ReconfigureOutcome
    suspend fun exportData(): String

    /** Replaces the whole account by the export; how many records came back. */
    suspend fun importData(payload: String): Int

    /** Erases the account and all of its data, for good. The caller signs out afterwards. */
    suspend fun deleteAccount()

    companion object {
        val live = object : SettingsClient {
            override suspend fun firstName() = GraphQLClient.fetch(MeQuery()).me.meFields.firstName

            override suspend fun sharing(): SharingSummary {
                val data = GraphQLClient.fetch(SharingSettingsQuery())
                return SharingSummary(data.me.firstName, data.myHousehold?.householdFields?.members.orEmpty().count { !it.isMe })
            }

            override suspend fun changelog() = GraphQLClient.fetch(ChangelogQuery()).changelog.map { entry ->
                ChangelogVersion(
                    entry.version,
                    entry.date?.let { runCatching { OffsetDateTime.parse(it).toInstant() }.getOrNull() },
                    entry.notes,
                )
            }

            override suspend fun reconfigure(rows: Int, cols: Int, zones: Int, cellarId: String?): ReconfigureOutcome {
                val result = GraphQLClient.perform(
                    ReconfigureCellarMutation(rows = rows, cols = cols, zones = zones, cellarId = cellarId.asOptional()),
                ).reconfigureCellar
                result.onCellarInfo?.let {
                    return ReconfigureOutcome.Success(CellarSettingsInfo(it.rows, it.cols, it.zones, it.capacity, it.placedCount))
                }
                return result.onCellarReconfigureBlocked?.let { ReconfigureOutcome.Blocked(it.outOfBoundsCount) }
                    ?: throw ApiError.InvalidResponse()
            }

            override suspend fun exportData() = GraphQLClient.fetch(ExportDataQuery()).exportData

            override suspend fun importData(payload: String): Int =
                with(GraphQLClient.perform(ImportDataMutation(payload = payload)).importData) {
                    wines + cellar + tasting + recommendation + gift + journal
                }

            override suspend fun deleteAccount() {
                GraphQLClient.perform(DeleteAccountMutation(), changesData = false, allowedWithoutPlan = true)
            }
        }
    }
}
