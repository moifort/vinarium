import Foundation
import SwiftUI

/// The home tab's figures and shortlists. It opens on what it showed last time: its
/// `SnapshotCache` hands the last dashboard back from disk before anything is asked of
/// the network, and the first fetch replaces it silently instead of behind a loader.
@MainActor @Observable
final class DashboardViewModel {
    init() {
        let cached = cache.read()
        data = cached
        if let cached {
            pageContent = Self.map(cached)
            Self.prewarmLandscapes(for: pageContent)
        }
    }

    var data: DashboardData?
    /// Pre-mapped view content, rebuilt only when `data` changes instead of on
    /// every SwiftUI body evaluation.
    private(set) var pageContent: DashboardPage.Content?
    private(set) var offers: [String: RebuyOffer] = [:]
    private(set) var offerRevision = 0

    private var nextOfferCheck = Date.distantPast

    /// A failed quote never hides a wine. Merchant quotes live only in memory. Resuming
    /// the task after a tab switch reuses them until expiry or a home reload.
    func refreshOffers() async {
        guard offerRevision > 0, let data, !data.rebuy.isEmpty else { return }
        let revision = offerRevision
        offers = offers.filter { $0.value.isFresh }
        if nextOfferCheck <= .now {
            let quotes = try? await DashboardAPI.rebuyOffers()
            guard !Task.isCancelled, revision == offerRevision else { return }
            offers = (quotes ?? [:]).filter { $0.value.isFresh }
            let retry = Date.now.addingTimeInterval(quotes == nil ? 60 : 300)
            let expiry = offers.values.map(\.expiresAt).min() ?? retry
            nextOfferCheck = offers.count == data.rebuy.count ? expiry : min(expiry, retry)
        }
        // Also expire a quote when a detail sheet remains open across its cutoff.
        while let expiry = offers.values.map(\.expiresAt).min() {
            try? await Task.sleep(for: .seconds(max(0, expiry.timeIntervalSinceNow)))
            guard !Task.isCancelled, revision == offerRevision else { return }
            offers = offers.filter { $0.value.isFresh }
        }
    }

    var isLoading = false
    var error: String?

    /// The last dashboard on disk. Bump the version whenever `DashboardData` changes
    /// shape.
    private let cache = SnapshotCache<DashboardData>("dashboard", version: 6)

    /// A cellar worth opening the app for. Below this the app is a form that was
    /// filled in once; above it, it is being used.
    private static let stockedThreshold = 10
    /// How many rows the home's short lists show; the title opens the rest.
    private static let listLength = 3
    /// How many cards the carousel holds, the dots staying readable.
    private static let cardCount = 6

    func load() async {
        isLoading = true
        error = nil
        do {
            let fetched = try await DashboardAPI.getData()
            let mapped = Self.map(fetched)
            // Over the page already on screen, the shortlists' rows slide into place
            // and the figures roll over rather than the page snapping to the answer.
            withAnimation(data == nil ? nil : .smooth) {
                offers = [:]
                nextOfferCheck = .distantPast
                offerRevision += 1
                data = fetched
                pageContent = mapped
            }
            Self.prewarmLandscapes(for: mapped)
            let cache = cache
            Task.detached { cache.write(fetched) }
            if fetched.bottleCount >= Self.stockedThreshold {
                trackOnce(.cellarStocked(bottles: fetched.bottleCount))
            }
        } catch {
            self.error = reportError(error)
        }
        isLoading = false
    }

    /// Shows a favourite added or taken off at once, before the reload the mutation
    /// asks for answers: the hero's heart, the figure and the shelf.
    func markFavorite(id: String, _ isFavorite: Bool) {
        guard let current = data,
              let wine = current.readyToDrink.first(where: { $0.id == id }),
              wine.isFavorite != isFavorite
        else { return }
        let ready = current.readyToDrink.map { $0.id == id ? $0.with(isFavorite: isFavorite) : $0 }
        let favorites = isFavorite
            ? [DashboardFavorite(wine)] + current.favorites.filter { $0.id != id }
            : current.favorites.filter { $0.id != id }
        let patched = DashboardData(
            bottleCount: current.bottleCount,
            capacity: current.capacity,
            cellars: current.cellars,
            totalValue: current.totalValue,
            readyToDrinkCount: current.readyToDrinkCount,
            favoriteCount: max(current.favoriteCount + (isFavorite ? 1 : -1), 0),
            readyToDrink: ready,
            favorites: favorites,
            lastBottle: current.lastBottle,
            lastExit: current.lastExit,
            history: current.history,
            hasMultipleCellars: current.hasMultipleCellars,
            rebuy: current.rebuy
        )
        withAnimation(.smooth) {
            data = patched
            pageContent = Self.map(patched)
        }
    }

    /// Pre-render the top featured wines' detail-page landscapes off the main
    /// thread so tapping any featured wine opens with its painted vineyard cached.
    private static func prewarmLandscapes(for content: DashboardPage.Content?) {
        guard let content, !content.featured.isEmpty else { return }
        let width = 402
        let pageHeight = Int(WineDetailPage.heroHeight)
        var targets: [(scene: VineyardLandscape.Scene, layout: VineyardLandscape.Layout, dark: Bool, width: Int, height: Int)] = []
        for item in content.featured.prefix(3) where item.photo == nil {
            targets.append((item.scene, .page, false, width, pageHeight))
        }
        if !targets.isEmpty { VineyardLandscape.prewarm(scenes: targets) }
    }

    private static func map(_ data: DashboardData) -> DashboardPage.Content {
        // The wines due soonest come first among the ready ones.
        let ready = data.readyToDrink.filter(\.urgent) + data.readyToDrink.filter { !$0.urgent }
        // The latest moves in and out of the cellar, mixed, one row per wine and direction.
        var seen = Set<String>()
        let moves = data.history.filter { seen.insert("\($0.type)-\($0.wineId)").inserted }
        return .init(
            figures: .init(
                bottleCount: data.bottleCount,
                readyCount: data.readyToDrinkCount,
                favoriteCount: data.favoriteCount,
                totalValue: data.totalValue
            ),
            cellars: data.cellars,
            featured: ready.prefix(cardCount).map { wine in
                .init(
                    id: wine.id,
                    beverageType: wine.beverageType,
                    subtype: wine.subtype,
                    color: wine.color,
                    producer: ProducerOverline.text(for: wine.producer, name: wine.name),
                    name: wine.name,
                    vintage: wine.vintage,
                    domain: ProducerOverline.domain(for: wine.producer, name: wine.name),
                    urgent: wine.urgent,
                    drinkUntil: wine.drinkUntil,
                    position: wine.position,
                    cellarName: wine.cellarName,
                    hasMultipleCellars: data.hasMultipleCellars ?? (wine.cellarName != nil),
                    cellarRows: wine.cellarRows,
                    cellarCols: wine.cellarCols,
                    isFavorite: wine.isFavorite,
                    stock: wine.stock,
                    labelFamily: wine.labelFamily,
                    labelTraits: wine.labelTraits,
                    appellation: wine.appellation,
                    region: wine.region,
                    country: wine.country,
                    classification: wine.classification
                )
            },
            recent: moves.prefix(listLength).map { event in
                .init(
                    id: event.id,
                    wineId: event.wineId,
                    beverageType: event.wineBeverageType,
                    subtype: event.wineSubtype,
                    color: event.wineColor,
                    producer: ProducerOverline.text(for: event.producer, name: event.wineName),
                    name: event.wineName,
                    vintage: event.wineVintage,
                    domain: ProducerOverline.domain(for: event.producer, name: event.wineName),
                    position: event.position,
                    hasLeftCellar: !event.isEntry,
                    labelFamily: event.labelFamily,
                    labelTraits: event.labelTraits,
                    identifier: event.isEntry ? "recent-move-entry" : "recent-move-exit"
                )
            },
            favorites: data.favorites.map { favorite in
                .init(
                    id: favorite.id,
                    wineId: favorite.id,
                    beverageType: favorite.beverageType,
                    subtype: favorite.subtype,
                    color: favorite.color,
                    producer: ProducerOverline.text(for: favorite.producer, name: favorite.name),
                    name: favorite.name,
                    vintage: favorite.vintage,
                    domain: ProducerOverline.domain(for: favorite.producer, name: favorite.name),
                    caption: favorite.caption,
                    position: (favorite.stock ?? 0) > 0 ? favorite.position : nil,
                    labelFamily: favorite.labelFamily,
                    labelTraits: favorite.labelTraits,
                    appellation: favorite.appellation,
                    classification: favorite.classification,
                    price: favorite.estimatedPrice
                )
            },
            rebuy: data.rebuy
        )
    }
}
