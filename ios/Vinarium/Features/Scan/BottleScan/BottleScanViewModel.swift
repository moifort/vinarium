import Foundation
import SwiftUI
import UIKit

/// One photo, several bottles: the photo is read, the reader keeps, counts and
/// corrects the wines found, then every bottle is placed in the cellar one after
/// another, or left out of it for later.
@MainActor @Observable
final class BottleScanViewModel {
    enum Step: Equatable {
        case camera
        case detecting
        case checklist
        case noResult
        case adding
        /// The bottle of `bottles` being placed.
        case placing(Int)
        case done
    }

    private(set) var step: Step = .camera
    private(set) var wines: [DetectedWine] = []
    private(set) var kept: Set<Int> = []
    /// Each row's bottle, cut from the photo.
    private(set) var thumbnails: [Int: UIImage] = [:]
    /// The bottles written, in the order they are placed.
    private(set) var bottles: [AddedBottle] = []
    /// For each bottle written, the checklist line it came from.
    private var wineOfBottle: [Int] = []
    private var positions: [String: BottlePlace] = [:]
    var error: String?
    /// The plan does not cover it, or its allowance is spent.
    var paywallShown = false

    private let client: BottleScanClient
    private var labelTask: Task<[Int: Data], Never>?

    init(client: BottleScanClient = .live) {
        self.client = client
    }

    // MARK: Reading the photo

    func detect(jpeg: Data) async {
        labelTask?.cancel()
        labelTask = nil
        step = .detecting
        error = nil
        do {
            let found = try await client.detect(jpeg)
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
            thumbnails = await Self.thumbnails(of: found, in: jpeg)
            step = .checklist
        } catch {
            step = .camera
            handle(error)
        }
    }

    /// Back to the camera for another photo.
    func retake() {
        labelTask?.cancel()
        labelTask = nil
        wines = []
        kept = []
        thumbnails = [:]
        step = .camera
    }

    // MARK: The checklist

    func isKept(_ id: Int) -> Bool { kept.contains(id) }

    /// An unreadable label is named first: the row opens its correction instead.
    func toggle(_ id: Int) {
        guard let wine = wines.first(where: { $0.id == id }), wine.isNamed else { return }
        if kept.contains(id) { kept.remove(id) } else { kept.insert(id) }
    }

    func setCount(_ count: Int, of id: Int) {
        guard let index = wines.firstIndex(where: { $0.id == id }) else { return }
        let grew = count > wines[index].count
        wines[index].count = min(max(count, 1), Self.maxBottles)
        // Adding a bottle of a wine left out means it is wanted after all.
        if grew && wines[index].isNamed { kept.insert(id) }
    }

    /// The reader's own words win over the reading; the wine is kept.
    func correct(_ id: Int, name: String, domain: String?, vintage: Int?, color: WineColor?) {
        guard let index = wines.firstIndex(where: { $0.id == id }) else { return }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        wines[index].label = wines[index].label.corrected(
            name: name,
            domain: domain.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 },
            vintage: vintage,
            color: color
        )
        kept.insert(id)
    }

    var keptWines: [DetectedWine] { wines.filter { kept.contains($0.id) } }
    var keptBottleCount: Int { keptWines.reduce(0) { $0 + $1.count } }

    /// The server takes at most this many bottles in one add.
    static let maxBottles = 24

    // MARK: Adding

    func addKept() async {
        let keptWines = keptWines
        guard !keptWines.isEmpty, keptBottleCount <= Self.maxBottles else { return }
        step = .adding
        error = nil
        do {
            let store = HybridLabelStore()
            let added = try await client.add(keptWines)
            bottles = added
            wineOfBottle = Self.lines(of: added, from: keptWines)
            if let labels = await labelTask?.value {
                var byBottle: [String: Data] = [:]
                for (bottle, line) in zip(added, wineOfBottle) {
                    byBottle[bottle.id] = labels[line]
                }
                await store.save(byBottle)
            }
            labelTask = nil
            positions = [:]
            for _ in added { track(.bottleAdded(source: .scan)) }
            step = added.isEmpty ? .done : .placing(0)
        } catch {
            step = .checklist
            handle(error)
        }
    }

    /// The bottles come back in the order the wines were sent, `count` per wine.
    private static func lines(of bottles: [AddedBottle], from wines: [DetectedWine]) -> [Int] {
        let lines = wines.flatMap { wine in Array(repeating: wine.id, count: wine.count) }
        // A different count would mean the server split them otherwise: each
        // bottle is then its own line rather than a wrong one.
        guard lines.count == bottles.count else { return bottles.indices.map { -1 - $0 } }
        return lines
    }

    // MARK: Placing

    var currentBottle: AddedBottle? {
        guard case let .placing(index) = step, bottles.indices.contains(index) else { return nil }
        return bottles[index]
    }

    var progress: CellarPlacementPage.Progress? {
        guard case let .placing(index) = step, wineOfBottle.indices.contains(index) else { return nil }
        let line = wineOfBottle[index]
        let sameWine = wineOfBottle.indices.filter { wineOfBottle[$0] == line }
        return CellarPlacementPage.Progress(
            bottle: index + 1,
            bottles: bottles.count,
            ofWine: (sameWine.firstIndex(of: index) ?? 0) + 1,
            wineBottles: sameWine.count
        )
    }

    func placed(at position: BottlePlace) {
        guard let bottle = currentBottle else { return }
        positions[bottle.id] = position
        next()
    }

    /// The bottle stays out of the cellar; the next one comes.
    func later() {
        next()
    }

    /// Every bottle left waits out of the cellar.
    func stopPlacing() {
        step = .done
    }

    private func next() {
        guard case let .placing(index) = step else { return }
        step = index + 1 < bottles.count ? .placing(index + 1) : .done
    }

    // MARK: The closing screen

    var placedCount: Int { positions.count }
    var laterCount: Int { bottles.count - positions.count }

    /// One line per wine, its bottles' slots in the order they were placed.
    var placedWines: [PlacedWine] {
        var order: [Int] = []
        var byLine: [Int: [AddedBottle]] = [:]
        for (index, bottle) in bottles.enumerated() {
            let line = wineOfBottle.indices.contains(index) ? wineOfBottle[index] : -1 - index
            if byLine[line] == nil { order.append(line) }
            byLine[line, default: []].append(bottle)
        }
        return order.compactMap { line in
            guard let group = byLine[line], let first = group.first else { return nil }
            return PlacedWine(
                id: first.id,
                name: first.name,
                beverageType: first.beverageType,
                color: first.color,
                bottles: group.count,
                positions: group.compactMap { positions[$0.id] }
            )
        }
    }

    // MARK: Errors

    private func handle(_ error: Error) {
        if let apiError = error as? APIError,
           apiError.domainCode == "PREMIUM_REQUIRED" || apiError.domainCode == "QUOTA_EXHAUSTED" {
            paywallShown = true
            return
        }
        if let apiError = error as? APIError, apiError.domainCode == "DAILY_LIMIT_REACHED" {
            self.error = String(localized: "Beaucoup de photos lues aujourd'hui. Les suivantes seront lues demain.")
            return
        }
        if error is CancellationError { return }
        self.error = reportError(error)
    }

    // MARK: Thumbnails

    /// Each row shows the first of its bottles, cut from the photo off the main actor.
    private static func thumbnails(of wines: [DetectedWine], in jpeg: Data) async -> [Int: UIImage] {
        let boxes = wines.compactMap { wine in wine.firstBox.map { (wine.id, $0) } }
        return await Task.detached(priority: .userInitiated) {
            guard let image = UIImage(data: jpeg)?.normalizedUp(), let cgImage = image.cgImage else {
                return [:]
            }
            let width = CGFloat(cgImage.width)
            let height = CGFloat(cgImage.height)
            var result: [Int: UIImage] = [:]
            for (id, box) in boxes {
                let rect = CGRect(
                    x: box.minX * width,
                    y: box.minY * height,
                    width: box.width * width,
                    height: box.height * height
                ).integral
                if let cut = cgImage.cropping(to: rect) {
                    result[id] = UIImage(cgImage: cut)
                }
            }
            return result
        }.value
    }
}

private extension UIImage {
    /// The pixels turned upright, so the boxes, given on the upright photo, fall
    /// on the bottles.
    func normalizedUp() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
