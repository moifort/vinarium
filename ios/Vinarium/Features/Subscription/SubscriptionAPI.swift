import Apollo
import Foundation

/// What the account is on, as the server decided it.
enum SubscriptionPlan: String, Sendable {
    /// No subscription, never or no longer: the wall stands in for the app.
    case none
    case premium
}

/// What the server says the account is entitled to. `appAccountToken` is the UUID
/// a purchase must carry to be recognised — the app never derives it, it asks.
struct EntitlementState: Sendable {
    let plan: SubscriptionPlan
    let appAccountToken: UUID?
    let productId: String?
    let expiresOn: Date?

    var isPremium: Bool { plan == .premium }
}

enum SubscriptionAPI {
    /// The plan in force, as the server decides it.
    static func load() async throws -> EntitlementState {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.SubscriptionStateQuery()
        )
        return state(data.entitlement.fragments.entitlementFields)
    }

    /// Hand a transaction the App Store signed to the server, which verifies it
    /// and grants Premium. The only path to Premium there is.
    static func sync(signedTransaction: String) async throws -> EntitlementState {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.SyncEntitlementMutation(signedTransaction: signedTransaction),
            changesData: false,
            allowedWithoutPlan: true
        )
        return state(data.syncEntitlement.fragments.entitlementFields)
    }

    static func state(_ entitlement: VinariumGraphQL.EntitlementFields) -> EntitlementState {
        EntitlementState(
            plan: plan(entitlement.plan),
            appAccountToken: UUID(uuidString: entitlement.appAccountToken),
            productId: entitlement.productId,
            expiresOn: entitlement.expiresOn.flatMap { GraphQLHelpers.parseISO8601($0) }
        )
    }

    /// A plan this build does not know is taken for a subscription: the app
    /// stays usable, and the server still refuses what costs money.
    private static func plan(_ plan: GraphQLEnum<VinariumGraphQL.Plan>) -> SubscriptionPlan {
        switch plan {
        case .case(.none): .none
        case .case(.premium), .unknown: .premium
        }
    }
}
