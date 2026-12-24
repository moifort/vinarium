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
    private let cache = SnapshotCache<WinesShowcase>("wines-showcase", version: 1)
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
            // Each of these views comes back whole, whatever the page size asked.
            async let inCellar = wines(.all, status: .inCellar)
            async let tasted = wines(.all, status: .consumed)
            async let favorites = wines(.favorites)
            async let gifted = wines(.gifted)
            async let recommended = wines(.recommended)
            let fetched = try await WinesShowcase(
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

    private func wines(_ mode: WineListMode, status: WineStatusFilter = .all) async throws -> [Wine] {
        try await WineAPI.list(
            mode: mode, sort: .updatedAt, sortDescending: true, statusFilter: status,
            color: nil, beverageType: nil, limit: 15, after: nil
        ).items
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
