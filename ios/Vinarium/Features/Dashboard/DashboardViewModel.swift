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
    var isLoading = false
    var error: String?

    /// The last dashboard on disk. Bump the version whenever `DashboardData` changes
    /// shape.
    private let cache = SnapshotCache<DashboardData>("dashboard", version: 10)

    /// A cellar worth opening the app for. Below this the app is a form that was
    /// filled in once; above it, it is being used.
    private static let stockedThreshold = 10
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
            ? [DashboardShelfWine(wine)] + current.favorites.filter { $0.id != id }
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
            recentTastings: current.recentTastings.map { wine in
                guard wine.id == id else { return wine }
                var updated = wine
                updated.isFavorite = isFavorite
                return updated
            },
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
        // Keep individual placements, even when the same wine moved more than once.
        let moves = data.history.lazy.filter { $0.isEntry || $0.hasLeftCellar }.prefix(3)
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
                    hasSlot: wine.hasSlot,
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
            tastings: data.recentTastings.map(shelfItem),
            recent: moves.enumerated().map { index, event in
                event.activityItem(index: index, cellarIDs: data.cellars.map(\.id))
            },
            favorites: data.favorites.map(shelfItem)
        )
    }

    private static func shelfItem(_ wine: DashboardShelfWine) -> HomeWineList.Item {
        .init(
            id: wine.id,
            wineId: wine.id,
            beverageType: wine.beverageType,
            subtype: wine.subtype,
            color: wine.color,
            producer: ProducerOverline.text(for: wine.producer, name: wine.name),
            name: wine.name,
            vintage: wine.vintage,
            domain: ProducerOverline.domain(for: wine.producer, name: wine.name),
            caption: wine.caption,
            position: (wine.stock ?? 0) > 0 ? wine.place : nil,
            labelFamily: wine.labelFamily,
            labelTraits: wine.labelTraits,
            appellation: wine.appellation,
            classification: wine.classification,
            price: wine.estimatedPrice,
            date: wine.tastingDate,
            rating: wine.rating,
            isFavorite: wine.isFavorite
        )
    }
}

extension DashboardHistoryEvent {
    /// `cellarIDs` are the household's cellars, to tell when the move must name its own.
    @MainActor func activityItem(index: Int, cellarIDs: [String] = []) -> HomeWineList.Item {
        .init(
            id: "\(index)-\(id)",
            wineId: wineId,
            beverageType: wineBeverageType,
            subtype: wineSubtype,
            color: wineColor,
            producer: ProducerOverline.text(for: producer, name: wineName),
            name: wineName,
            vintage: wineVintage,
            domain: ProducerOverline.domain(for: producer, name: wineName),
            position: place,
            cellar: cellar?.shown(at: place, among: cellarIDs),
            hasLeftCellar: hasLeftCellar,
            memberName: memberName,
            labelFamily: labelFamily,
            labelTraits: labelTraits,
            date: date
        )
    }
}
