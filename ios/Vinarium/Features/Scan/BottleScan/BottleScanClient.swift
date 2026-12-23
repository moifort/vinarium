import Foundation

/// The calls of a photo of several bottles, as closures a test or a preview
/// replaces one by one.
struct BottleScanClient: Sendable {
    var detect: @Sendable (_ jpeg: Data) async throws -> [DetectedWine]
    var add: @Sendable (_ wines: [DetectedWine]) async throws -> [AddedBottle]
    /// The slots of a cellar, the primary one when `cellarId` is nil; nil when that
    /// cellar is gone.
    var plan: @Sendable (_ cellarId: String?) async throws -> CellarSlots?
    /// Puts a bottle in a cellar, or moves one that already stands in one.
    var place: @Sendable (_ bottleId: String, _ spot: BottleSpot, _ isMove: Bool) async throws -> Void
}

extension BottleScanClient {
    static let live = BottleScanClient(
        detect: { try await BottleScanAPI.detect(jpeg: $0) },
        add: { try await BottleScanAPI.add($0) },
        plan: { try await BottleScanAPI.plan(cellarId: $0) },
        place: { try await BottleScanAPI.place($0, in: $1, isMove: $2) }
    )

    /// Answers the shelf of the fixtures and adds whatever is sent, one id per bottle.
    static let preview = BottleScanClient(
        detect: { _ in DetectedWine.shelf },
        add: { wines in
            wines.enumerated().flatMap { index, wine in
                (0 ..< wine.count).map { n in
                    AddedBottle(
                        id: "\(index)-\(n)",
                        name: wine.label.name,
                        beverageType: wine.label.beverageType,
                        color: wine.label.color,
                        vintage: wine.label.vintage
                    )
                }
            }
        },
        plan: { _ in .preview },
        place: { _, _, _ in }
    )
}
