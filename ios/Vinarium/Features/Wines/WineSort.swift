import Foundation

/// How the list is ordered. Each has the one direction that reads well, and what has no
/// value closes the list.
enum WineSort: String, CaseIterable, Identifiable, Sendable {
    case recent, rating, price, vintage, region
    var id: String { rawValue }

    var label: String {
        switch self {
        case .recent: String(localized: "Récents")
        case .rating: String(localized: "Note")
        case .price: String(localized: "Prix")
        case .vintage: String(localized: "Millésime")
        case .region: String(localized: "Région")
        }
    }

    /// The latest and the best first; the cheapest, the oldest and A first.
    var isDescending: Bool { self == .recent || self == .rating }
}

extension WineSort {
    /// A section of the list.
    struct Group: Equatable {
        let header: Header
        var wines: [Wine]

        static func == (left: Self, right: Self) -> Bool {
            left.header == right.header && left.wines.map(\.id) == right.wines.map(\.id)
        }
    }

    enum Header: Hashable, Sendable {
        case stars(Int)
        case title(String)
    }

    /// The order the server pages the whole list in, for the views that come back whole.
    func sorted(_ wines: [Wine]) -> [Wine] {
        func known<Value: Comparable>(_ left: Value?, _ right: Value?) -> Bool? {
            guard left != right else { return nil }
            guard let left else { return false }
            guard let right else { return true }
            return isDescending ? left > right : left < right
        }
        return wines.sorted { left, right in
            let isBefore: Bool? = switch self {
            case .recent: nil
            case .rating: known(left.rating, right.rating) ?? (left.rating == nil ? Self.before(left.wait, right.wait) : nil)
            case .price: known(left.knownPrice, right.knownPrice)
            case .vintage: known(left.vintage, right.vintage)
            case .region: Self.before(left.region, right.region)
            }
            if let isBefore { return isBefore }
            return left.updatedAt != right.updatedAt ? left.updatedAt > right.updatedAt : left.id > right.id
        }
    }

    private static func before(_ left: Wine.Wait, _ right: Wine.Wait) -> Bool? {
        left == right ? nil : left.rawValue < right.rawValue
    }

    private static func before(_ left: String?, _ right: String?) -> Bool? {
        switch (left, right) {
        case (nil, nil): nil
        case (nil, _): false
        case (_, nil): true
        case let (left?, right?):
            switch left.localizedCompare(right) {
            case .orderedSame: nil
            case let order: order == .orderedAscending
            }
        }
    }

    /// Wines already in order, cut into sections that keep it.
    func groups(of wines: [Wine]) -> [Group] {
        var groups: [Group] = []
        var index: [Header: Int] = [:]
        for wine in wines {
            let header = header(of: wine)
            if let known = index[header] {
                groups[known].wines.append(wine)
            } else {
                index[header] = groups.count
                groups.append(Group(header: header, wines: [wine]))
            }
        }
        return groups
    }

    private func header(of wine: Wine) -> Header {
        switch self {
        case .recent:
            return .title(Self.month(of: wine.updatedAt))
        case .rating:
            if let rating = wine.rating { return .stars(rating) }
            return .title(wine.wait.title)
        case .price:
            return .title(Self.band(of: wine.knownPrice))
        case .vintage:
            return .title(wine.vintage.map(String.init) ?? String(localized: "Sans millésime"))
        case .region:
            return .title(wine.region ?? String(localized: "Sans région"))
        }
    }

    /// "Décembre 2026": a heading, so its first letter is a capital in every language.
    private static func month(of date: Date) -> String {
        let text = date.formatted(.dateTime.month(.wide).year())
        return text.prefix(1).localizedUppercase + text.dropFirst()
    }

    /// The limits are in euros, like the stored price; they read in the currency shown.
    private static func band(of price: Double?) -> String {
        switch price {
        case nil: String(localized: "Sans prix")
        case let price? where price < 30: String(localized: "Moins de \(Money.glued(30))")
        case let price? where price <= 100: String(localized: "De \(Money.glued(30)) à \(Money.glued(100))")
        default: String(localized: "Plus de \(Money.glued(100))")
        }
    }
}

extension Wine {
    /// A price of zero is a lookup that found nothing, as on the server.
    var knownPrice: Double? { purchasePrice.flatMap { $0 > 0 ? $0 : nil } }

    /// Why a drink has no stars. The server orders the unrated ones the same way.
    enum Wait: Int {
        case stars, tasting, advice

        var title: String {
            switch self {
            case .stars: String(localized: "À noter")
            case .tasting: String(localized: "Pas encore goûtés")
            case .advice: String(localized: "Liste d’envies")
            }
        }
    }

    var wait: Wait {
        if consumedDate != nil { return .stars }
        return isRecommended ? .advice : .tasting
    }
}
