import Foundation

/// Which drinks the list shows: a view of its menu, or what a card of the first page opens.
enum WineListScope: Hashable, Sendable {
    case all, inCellar, tasted, favorites, wishes
    case gifts
    /// A region, a country or a style.
    case card(WinesShowcase.Card)
    case domain(String)

    /// The views the menu offers, whatever the list was opened on.
    static let views: [Self] = [.all, .inCellar, .tasted, .favorites, .wishes]

    var name: String {
        switch self {
        case .all: String(localized: "Tout")
        case .inCellar: String(localized: "En cave")
        case .tasted: String(localized: "Goûtés")
        case .favorites: String(localized: "Mes préférés")
        case .wishes: String(localized: "Liste d’envies")
        case .gifts: String(localized: "Cadeaux")
        case let .card(card): card.name
        case let .domain(name): name
        }
    }

    /// Names the scope for a snapshot's file.
    fileprivate var key: String {
        switch self {
        case .all: "all"
        case .inCellar: "in-cellar"
        case .tasted: "tasted"
        case .favorites: "favorites"
        case .wishes: "wishes"
        case .gifts: "gifts"
        case let .card(.region(name)): "region-" + Self.slug(name)
        case let .card(.country(_, code, _)): "country-" + Self.slug(code)
        case .card(.abroad): "abroad"
        case let .card(.style(type, subtype)): "style-\(type.rawValue)-\(subtype.rawValue)"
        case let .domain(name): "domain-" + Self.slug(name)
        }
    }

    private static func slug(_ text: String) -> String {
        String(VineyardAtlas.folded(text).replacing(" ", with: "-").prefix(60))
    }
}

/// What the list shows and in which order. A link gives the whole of it, so that none hides
/// part of what it promised; the list keeps it while a drink opened from it is read.
struct WineListFilters: Hashable, Sendable {
    var scope: WineListScope = .all
    var sort: WineSort = .recent
    var kind: WinesShowcase.Kind?

    static let all = Self()
    static let tasted = Self(scope: .tasted)
    static let favorites = Self(scope: .favorites)
    static let wishes = Self(scope: .wishes)

    /// The name of what was filtered, or of the whole list.
    var title: String {
        if scope != .all { return scope.name }
        // A kind without a pill of its own has nowhere else to show.
        if let kind, !WinesShowcase.Kind.pills.contains(kind) { return kind.name }
        return String(localized: "Tous les alcools")
    }

    /// Whether the menu changed what the list opens on by default.
    var isMenuActive: Bool { sort != .recent || (scope != .all && WineListScope.views.contains(scope)) }

    /// Names the snapshot of the list under these filters: each keeps its own first page,
    /// so coming back to it shows its rows at once.
    var cacheKey: String {
        ["wine-list", scope.key, sort.rawValue, kind?.rawValue ?? "any"].joined(separator: "-")
    }
}
