import Apollo
import ApolloAPI
import Foundation
import os

extension Notification.Name {
    /// Posted once a data-changing GraphQL mutation succeeds, so open tabs mark
    /// themselves dirty and reload only when something actually changed instead
    /// of refetching on every tab switch.
    static let vinariumDataDidChange = Notification.Name("VinariumDataDidChange")
}

enum GraphQLHelpers {
    private static let formatterLock = OSAllocatedUnfairLock()
    private nonisolated(unsafe) static let isoWithFraction: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private nonisolated(unsafe) static let isoWithoutFraction: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    private nonisolated(unsafe) static let isoDateOnly: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        // A calendar day has no UTC offset. Keep it on that day west of Greenwich too.
        formatter.timeZone = .autoupdatingCurrent
        return formatter
    }()

    // Cache fully disabled: `.networkOnly` never reads the normalized store, and
    // nothing in the app watches or reads it — avoids a class of stale/normalization bugs.
    static func fetch<Q: GraphQLQuery>(_ client: ApolloClient, query: Q) async throws -> Q.Data
    where Q.ResponseFormat == SingleResponseFormat {
        let response = try await client.fetch(query: query, cachePolicy: .networkOnly)
        return try unwrap(response)
    }

    static func perform<M: GraphQLMutation>(
        _ client: ApolloClient,
        mutation: M,
        changesData: Bool = true,
        allowedWithoutPlan: Bool = false
    ) async throws -> M.Data
    where M.ResponseFormat == SingleResponseFormat {
        if ReadOnlyCellar.isOn, !allowedWithoutPlan {
            await MainActor.run {
                NotificationCenter.default.post(name: .vinariumSubscriptionNeeded, object: nil)
            }
            throw APIError.domain(
                code: "PREMIUM_REQUIRED",
                messages: [String(localized: "Un abonnement est nécessaire pour modifier la cave.")]
            )
        }
        let response = try await client.perform(mutation: mutation)
        let data = try unwrap(response)
        if changesData {
            await MainActor.run {
                NotificationCenter.default.post(name: .vinariumDataDidChange, object: nil)
            }
        }
        return data
    }

    /// Turn a `GraphQLResponse` into its `Data`, surfacing GraphQL errors and
    /// missing data as `APIError`.
    private static func unwrap<O: GraphQLOperation>(_ response: GraphQLResponse<O>) throws -> O.Data {
        if let errors = response.errors, !errors.isEmpty {
            // The server names what went wrong in `extensions.code`. Screens that
            // react to a specific outcome (a spent scan allowance opening the
            // paywall) match on the code; everything else falls back to the
            // message, as before.
            if let code = errors.compactMap({ $0.extensions?["code"] as? String }).first {
                throw APIError.domain(code: code, messages: errors.compactMap(\.message))
            }
            throw APIError.graphQL(messages: errors.compactMap(\.message))
        }
        guard let data = response.data else {
            throw APIError.invalidResponse
        }
        return data
    }

    /// Decode an ISO-8601 date string from a GraphQL DateTime scalar using cached formatters.
    static func parseISO8601(_ string: String) -> Date? {
        formatterLock.withLock {
            isoWithFraction.date(from: string) ?? isoWithoutFraction.date(from: string)
        }
    }

    /// Decode an ISO-8601 date-only string ("2026-09-12") using a cached formatter.
    static func parseISODate(_ string: String) -> Date? {
        guard string.count == 10 else { return nil }
        return formatterLock.withLock {
            isoDateOnly.date(from: string)
        }
    }

    /// Format a Date into an ISO-8601 UTC string using a cached formatter.
    static func formatISO8601(_ date: Date) -> String {
        formatterLock.withLock {
            isoWithoutFraction.string(from: date)
        }
    }

    /// Wrap an optional Swift value into the GraphQLNullable form expected by
    /// generated operation initializers (`.some(...)` vs `.none`).
    static func graphQLNullable<T>(_ value: T?) -> GraphQLNullable<T> {
        value.map { .some($0) } ?? .none
    }

    /// String overload: an empty/blank optional string is treated as absent
    /// (`.none`), never sent as `""`. Many server fields are branded types that
    /// require at least one character (PlaceName, Region, Domain, …), so sending
    /// `""` is rejected as BAD_USER_INPUT.
    static func graphQLNullable(_ value: String?) -> GraphQLNullable<String> {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return .none }
        return .some(value)
    }
}

enum APIError: LocalizedError {
    case invalidResponse
    case httpError(Int)
    case graphQL(messages: [String])
    /// A refusal the server named, e.g. `QUOTA_EXHAUSTED`. Carries the code so a
    /// screen can act on it rather than only show its message.
    case domain(code: String, messages: [String])

    /// The code the server named, when it named one.
    var domainCode: String? {
        if case .domain(let code, _) = self { return code }
        return nil
    }

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return String(localized: "Réponse invalide du serveur")
        case .httpError(let code):
            return String(localized: "Erreur serveur (\(code))")
        case .graphQL(let messages), .domain(_, let messages):
            return messages.joined(separator: " — ")
        }
    }
}
