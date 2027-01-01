import Foundation

/// What the wine list asks of the server.
struct WineListClient: Sendable {
    /// A page of every drink, in the order asked, after the drink named.
    var page: @Sendable (_ kind: WinesShowcase.Kind?, _ sort: WineSort, _ limit: Int, _ after: String?) async throws -> WinePage
    /// Every drink of a scope narrower than the whole list.
    var whole: @Sendable (WineListScope) async throws -> [Wine]

    static let live = Self(
        page: { try await WineAPI.list(kind: $0, sort: $1, limit: $2, after: $3) },
        whole: { scope in
            switch scope {
            case .all: try await WineAPI.known()
            case .inCellar: try await WineAPI.whole(.inCellar)
            case .tasted: try await WineAPI.whole(.tasted)
            case .favorites: try await WineAPI.whole(.favorites)
            case .wishes: try await WineAPI.whole(.wishes)
            case .gifts: try await WineAPI.whole(.gifts)
            // Cut on the phone, with the very test that counted them on the first page.
            case let .card(card): try await WinesShowcase.wines(WineAPI.known(), in: card)
            case let .domain(name): try await WinesShowcase.wines(WineAPI.known(), from: name)
            }
        }
    )

    static let preview = Self(
        page: { _, _, _, _ in WinePage(items: [], hasMore: false) },
        whole: { _ in [] }
    )
}
