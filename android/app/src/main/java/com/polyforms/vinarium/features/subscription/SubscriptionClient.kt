package com.polyforms.vinarium.features.subscription

import com.polyforms.vinarium.graphql.SubscriptionStateQuery
import com.polyforms.vinarium.graphql.type.Plan
import com.polyforms.vinarium.shared.GraphQLClient

data class Entitlement(val hasPlan: Boolean, val hasHeldPlan: Boolean)

interface SubscriptionClient {
    suspend fun entitlement(): Entitlement

    companion object {
        val live = object : SubscriptionClient {
            override suspend fun entitlement(): Entitlement {
                val fields = GraphQLClient.fetch(SubscriptionStateQuery()).entitlement.entitlementFields
                // A plan this build does not know is a subscription: the server still refuses what costs money.
                val hasPlan = fields.plan != Plan.NONE
                return Entitlement(hasPlan, hasHeldPlan = hasPlan || fields.productId != null)
            }
        }
    }
}
