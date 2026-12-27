package com.polyforms.vinarium.features.onboarding

import com.polyforms.vinarium.graphql.CompleteOnboardingMutation
import com.polyforms.vinarium.graphql.LaunchQuery
import com.polyforms.vinarium.graphql.type.CompleteOnboardingInput
import com.polyforms.vinarium.graphql.type.Plan
import com.polyforms.vinarium.shared.GraphQLClient

/** Everything the opening of the app needs, read in one round trip. */
data class LaunchState(val onboardingCompleted: Boolean, val hasPlan: Boolean)

interface OnboardingClient {
    suspend fun launch(): LaunchState
    suspend fun complete(firstName: String, rows: Int, cols: Int, zones: Int)

    companion object {
        val live = object : OnboardingClient {
            override suspend fun launch(): LaunchState {
                val data = GraphQLClient.fetch(LaunchQuery())
                return LaunchState(
                    onboardingCompleted = data.me.meFields.onboardingCompleted,
                    hasPlan = data.entitlement.entitlementFields.plan != Plan.NONE,
                )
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
