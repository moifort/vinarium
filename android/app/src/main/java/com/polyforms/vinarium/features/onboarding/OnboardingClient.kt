package com.polyforms.vinarium.features.onboarding

import com.polyforms.vinarium.graphql.CompleteOnboardingMutation
import com.polyforms.vinarium.graphql.LaunchQuery
import com.polyforms.vinarium.graphql.type.CompleteOnboardingInput
import com.polyforms.vinarium.graphql.type.Plan
import com.polyforms.vinarium.shared.GraphQLClient
import kotlinx.coroutines.launch

/** Everything the opening of the app needs, read in one round trip. */
data class LaunchState(
    val onboardingCompleted: Boolean,
    val hasPlan: Boolean,
    /** Once had a plan, its own or its household's: it has a cellar to look at and to export. */
    val hasHeldPlan: Boolean = hasPlan,
)

interface OnboardingClient {
    suspend fun launch(): LaunchState
    suspend fun complete(firstName: String, rows: Int, cols: Int, zones: Int)

    companion object {
        val live = object : OnboardingClient {
            override suspend fun launch(): LaunchState {
                val data = GraphQLClient.fetch(LaunchQuery())
                val entitlement = data.entitlement.entitlementFields
                val hasPlan = entitlement.plan != Plan.NONE
                return LaunchState(data.me.meFields.onboardingCompleted, hasPlan, hasHeldPlan = hasPlan || entitlement.productId != null)
            }

            override suspend fun complete(firstName: String, rows: Int, cols: Int, zones: Int) {
                GraphQLClient.perform(
                    CompleteOnboardingMutation(
                        CompleteOnboardingInput(cols = cols, firstName = firstName, rows = rows, zones = zones),
                    ),
                )
            }
        }
    }
}
