import Foundation

/// One photo, several bottles: the photo is read, the reader counts, corrects or
/// drops the bottles found, then every one is placed in the cellar one after
/// another, or left out of it for later.
@MainActor @Observable
final class BottleScanViewModel {
    enum Step: Equatable {
        case camera
        case detecting
        /// The photo could not be read; `retry` reads it again.
        case unread
        case noResult
        case checklist
        case adding
        case placing
        case done
    }

    private(set) var step: Step = .camera
    private(set) var wines: [DetectedWine] = []
    private(set) var kept: Set<Int> = []
    /// The bottles written, being placed.
    private(set) var placement: BottlePlacementViewModel?
    var error: String?
    /// Nothing was written; the checklist is as the reader left it.
    var addFailed = false
    /// The plan does not cover it, or its allowance is spent.
    var paywallShown = false

    private let client: BottleScanClient
    private let cellar: CellarSummary?
    /// The last photo taken, to read it again after a failure.
    private var photo: Data?
    private var labelTask: Task<[Int: Data], Never>?

    /// `cellar` is the one the scanner was opened from: the placement opens on it, and
    /// needs no question when it keeps no slots.
    init(client: BottleScanClient = .live, cellar: CellarSummary? = nil) {
        self.client = client
        self.cellar = cellar
    }

    // MARK: Reading the photo

    func detect(jpeg: Data) async {
        labelTask?.cancel()
        labelTask = nil
        photo = jpeg
        step = .detecting
        error = nil
        do {
            let found = try await client.detect(jpeg)
            // The reader left the reading, or took another photo, meanwhile.
            guard step == .detecting, photo == jpeg else { return }
            guard !found.isEmpty else {
                step = .noResult
                return
            }
            wines = found
            if HybridLabelStore.enabled {
                labelTask = Task {
                    var labels: [Int: Data] = [:]
                    // Work one bottle at a time while the checklist is open.
                    for wine in found where wine.isNamed {
                        guard let traits = wine.label.hybridLabelTraits else { continue }
                        for box in wine.boxes {
                            guard !Task.isCancelled else { return [:] }
                            if let label = await HybridLabelExtractor.extract(
                                from: jpeg, traits: traits, bottleBox: box
                            ) {
                                labels[wine.id] = label
                                break
                            }
                        }
                    }
                    return labels
                }
            }
            kept = Set(found.filter(\.isNamed).map(\.id))
            step = .checklist
        } catch {
            guard step == .detecting, photo == jpeg else { return }
            if error is CancellationError || refuses(error) {
                step = .camera
            } else {
                _ = reportError(error)
                step = .unread
            }
        }
    }

    /// Reads the same photo again.
    func retry() async {
        guard let photo else { return retake() }
        await detect(jpeg: photo)
    }

    /// Back to the camera for another photo.
    func retake() {
        labelTask?.cancel()
        labelTask = nil
        wines = []
        kept = []
        photo = nil
        step = .camera
    }

    // MARK: The checklist

    /// Drops a line, or takes it back with the count it had.
    func toggle(_ id: Int) {
        guard let wine = wines.first(where: { $0.id == id }), wine.isNamed else { return }
        if kept.contains(id) { kept.remove(id) } else { kept.insert(id) }
    }

    /// Below one bottle, the line is dropped.
    func setCount(_ count: Int, of id: Int) {
        guard let index = wines.firstIndex(where: { $0.id == id }), wines[index].isNamed else { return }
        guard count > 0 else {
            kept.remove(id)
            return
        }
        wines[index].setCount(min(count, Self.maxBottles))
        kept.insert(id)
    }

    /// The reader's own words win over the reading; the bottle is kept.
    func correct(_ id: Int, with correction: BottleCorrection) {
        guard correction.isValid, let index = wines.firstIndex(where: { $0.id == id }) else { return }
        var wine = wines[index]
        let wasNamed = wine.isNamed
        // The bottles already in the cellar were those of what the photo read.
        if correction != BottleCorrection(wine.label) { wine.inCellar = 0 }
        wine.label = correction.applied(to: wine.label)
        if wasNamed {
            wines[index] = wine
        } else {
            // Named at last: on top, where the reader is looking.
            wines.remove(at: index)
            wines.insert(wine, at: 0)
        }
        kept.insert(id)
    }

    var keptWines: [DetectedWine] { wines.filter { kept.contains($0.id) } }
    /// A case kept still waits for its number of bottles.
    var needsCount: Bool { keptWines.contains(where: \.needsCount) }
    var keptBottleCount: Int { keptWines.reduce(0) { $0 + $1.count } }

    /// The server takes at most this many bottles in one add.
    static let maxBottles = 60

    // MARK: Adding

    func addKept() async {
        let keptWines = keptWines
        guard step == .checklist, !keptWines.isEmpty, !needsCount, keptBottleCount <= Self.maxBottles else { return }
        step = .adding
        error = nil
        do {
            let store = HybridLabelStore()
            let added = try await client.add(keptWines)
            let bottles = Self.toPlace(added, from: keptWines)
            if let labels = await labelTask?.value {
                var byBottle: [String: Data] = [:]
                for bottle in bottles { byBottle[bottle.id] = labels[bottle.line] }
                await store.save(byBottle)
            }
            labelTask = nil
            for _ in added { track(.bottleAdded(source: .scan)) }
            await startPlacing(bottles)
        } catch {
            step = .checklist
            guard !(error is CancellationError), !refuses(error) else { return }
            _ = reportError(error)
            addFailed = true
        }
    }

    /// The bottles come back in the order the wines were sent, `count` per wine.
    private static func toPlace(_ bottles: [AddedBottle], from wines: [DetectedWine]) -> [BottleToPlace] {
        let lines = wines.flatMap { wine in Array(repeating: wine, count: wine.count) }
        // A different count would mean the server split them otherwise: each
        // bottle is then its own line rather than a wrong one.
        guard lines.count == bottles.count else {
            return bottles.enumerated().map { BottleToPlace($1, line: -1 - $0) }
        }
        return zip(bottles, lines).map(BottleToPlace.init)
    }

    private func startPlacing(_ bottles: [BottleToPlace]) async {
        let cellarId = cellar.map { $0.isPrimary ? nil : $0.id } ?? CellarSelection.stored()
        let placement = BottlePlacementViewModel(bottles: bottles, cellarId: cellarId, client: client) { [weak self] in
            self?.step = .done
        }
        self.placement = placement
        if let cellar, cellar.isOpen { await placement.placeAll(inOpen: cellar) }
        if placement.current == nil { step = .done } else if step != .done { step = .placing }
    }

    // MARK: Errors

    /// Whether the server refused the call for the reader's plan or their day, and says so.
    private func refuses(_ error: Error) -> Bool {
        switch (error as? APIError)?.domainCode {
        case "PREMIUM_REQUIRED", "QUOTA_EXHAUSTED":
            paywallShown = true
        case "DAILY_LIMIT_REACHED":
            self.error = String(localized: "Beaucoup de photos lues aujourd'hui. Les suivantes seront lues demain.")
        default:
            return false
        }
        return true
    }
}
