import Foundation
import SwiftUI

/// The last tab's first page. It opens on what it showed last time, from disk, and the
/// server's answer replaces it in place.
@MainActor @Observable
final class WinesViewModel {
    private(set) var showcase: WinesShowcase?
    /// The recommenders' portraits kept on this phone, by wine.
    private(set) var portraits: [String: Data] = [:]
    private(set) var loadFailed = false

    /// Bump the version whenever `WinesShowcase` changes shape.
    private let cache = SnapshotCache<WinesShowcase>("wines-showcase", version: 2)
    private var inFlight: Task<Void, Never>?

    init() {
        showcase = cache.read()
    }

    /// One load at a time: a call made meanwhile waits for the same answer.
    func load() async {
        if let inFlight { return await inFlight.value }
        let task = Task { await fetch() }
        inFlight = task
        await task.value
        inFlight = nil
    }

    /// After a change: an answer already on its way may have been read before it, so the
    /// lists are asked again.
    func reload() async {
        await inFlight?.value
        await load()
    }

    private func fetch() async {
        loadFailed = false
        do {
            async let inCellar = WineAPI.whole(.inCellar)
            async let tasted = WineAPI.whole(.tasted)
            async let favorites = WineAPI.whole(.favorites)
            async let gifted = WineAPI.whole(.gifts)
            async let recommended = WineAPI.whole(.wishes)
            let fetched = try await Self.showcase(
                inCellar: inCellar, tasted: tasted, favorites: favorites, gifted: gifted, recommended: recommended
            )
            withAnimation(showcase == nil ? nil : .smooth) { showcase = fetched }
            let cache = cache
            Task.detached { cache.write(fetched) }
        } catch is CancellationError {
            return
        } catch {
            _ = reportError(error)
            loadFailed = true
        }
        await loadPortraits()
    }

    /// Thousands of drinks to group and to average: away from the page being scrolled.
    @concurrent private static func showcase(
        inCellar: [Wine], tasted: [Wine], favorites: [Wine], gifted: [Wine], recommended: [Wine]
    ) async -> WinesShowcase {
        WinesShowcase(inCellar: inCellar, tasted: tasted, favorites: favorites, gifted: gifted, recommended: recommended)
    }

    private func loadPortraits() async {
        let photos = CompanionPhotoCache()
        var found: [String: Data] = [:]
        for advice in showcase?.recommended ?? [] {
            let recommender = await photos.readPeople(for: advice.id).recommender
            if recommender?.name == advice.person { found[advice.id] = recommender?.thumbnail }
        }
        portraits = found
    }
}
