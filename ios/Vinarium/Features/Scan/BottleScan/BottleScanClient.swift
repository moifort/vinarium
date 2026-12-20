import Foundation

/// The calls of a photo of several bottles, as closures a test or a preview
/// replaces one by one.
struct BottleScanClient: Sendable {
    var detect: @Sendable (_ jpeg: Data) async throws -> [DetectedWine]
    var add: @Sendable (_ wines: [DetectedWine]) async throws -> [AddedBottle]
}

extension BottleScanClient {
    static let live = BottleScanClient(
        detect: { try await BottleScanAPI.detect(jpeg: $0) },
        add: { try await BottleScanAPI.add($0) }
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
        }
    )
}
