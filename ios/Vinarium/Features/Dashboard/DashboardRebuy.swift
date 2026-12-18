import Foundation

struct RebuyWine: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let name: String
    let producer: String?
    let vintage: Int?
    let color: WineColor?
    let isFavorite: Bool
    let estimatedPrice: Double?
    let rating: Int?
    let labelFamily: BottleArtwork.LabelFamily?
    var cuvee: String?
    var appellation: String?
    var subtype: BeverageSubtype?
    var labelTraits: BottleArtwork.LabelTraits?

    var title: String {
        guard let cuvee, !cuvee.isEmpty,
              name.range(of: cuvee, options: [.caseInsensitive, .diacriticInsensitive]) == nil
        else { return name }
        return "\(name) · \(cuvee)"
    }

    var savedPrice: String? {
        guard let estimatedPrice, estimatedPrice.isFinite, estimatedPrice > 0 else { return nil }
        return Money.formattedFromEur(estimatedPrice)
    }

    var comparisonURL: URL? {
        let terms = [String(localized: "Acheter"), producer, title, vintage.map(String.init), "75 cl"]
            .compactMap(\.self).joined(separator: " ")
        var url = URLComponents(string: "https://www.google.com/search")
        url?.queryItems = [URLQueryItem(name: "q", value: terms)]
        let query = url?.percentEncodedQuery
        url?.percentEncodedQuery = query?.replacingOccurrences(of: "+", with: "%2B")
        return url?.url
    }
}

/// A merchant quote, never a converted estimate or a stored purchase price.
struct RebuyOffer: Sendable {
    let merchant: String
    let url: URL
    let euroCents: Int
    let checkedAt: Date

    var expiresAt: Date { checkedAt.addingTimeInterval(6 * 60 * 60) }

    var isFresh: Bool {
        let now = Date.now
        return checkedAt <= now && now < expiresAt
    }

    func price(locale: Locale) -> String {
        (Decimal(euroCents) / 100).formatted(.currency(code: "EUR").locale(locale))
    }
}
