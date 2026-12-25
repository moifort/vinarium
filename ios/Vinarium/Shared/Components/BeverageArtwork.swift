import Foundation

/// The non-wine catalogue. Each drink is a photograph of its bottle and of its label
/// without a word; the app writes the actual name and localized kind on it. The scenery
/// illustrates a style, never supplying a region or country to the drink's data.
struct BeverageArtwork: Decodable, Sendable {
    struct Landscape: Decodable, Hashable, Sendable {
        let file: String
        let sky: String
        let ground: String
    }

    /// Measurements in the 160 × 300 drawing space, before scaling for display.
    struct Bottle: Decodable, Hashable, Sendable {
        struct Paper: Decodable, Hashable, Sendable {
            let top: CGFloat
            let height: CGFloat
            /// Seen face on.
            let width: CGFloat
            /// The glass it turns round and the angle it covers on each side; nil on a flat face.
            let radius: CGFloat?
            let reach: CGFloat?
        }

        /// The room left for the name, broken on as many lines as fit. Sizes and heights are
        /// shares of the paper's height, `tracking` and `leading` of the size, `width` of the
        /// paper laid flat.
        struct Name: Decodable, Hashable, Sendable {
            let font: String
            let ink: String
            let size: CGFloat
            let tracking: CGFloat
            /// Printed in gold leaf.
            let gilt: Bool
            let from: CGFloat
            let to: CGFloat
            let width: CGFloat
            let capitals: Bool
            let leading: CGFloat
        }

        struct Kind: Decodable, Hashable, Sendable {
            let font: String
            let ink: String
            let size: CGFloat
            let tracking: CGFloat
            let gilt: Bool
            /// Its baseline.
            let y: CGFloat
            /// The room it has on the paper laid flat, when a cartouche holds it.
            let width: CGFloat?
        }

        let file: String
        /// The outline it was photographed from (`BottleGlassware`).
        let model: String
        let top: CGFloat
        let glassWidth: CGFloat
        /// The dot beside the origin; nil keeps the drink's own tint.
        let swatch: String?
        let paper: Paper
        let name: Name
        let kind: Kind
    }

    let landscapes: [String: Landscape]
    let bottles: [String: Bottle]

    static let shipped: BeverageArtwork? = {
        guard let url = Bundle.main.url(forResource: "beverage-artwork", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }()

    /// A single key for the home, detail and thumbnails, including older rows
    /// with a missing subtype. Never pick a template from a different family.
    static func key(for type: BeverageType, subtype: BeverageSubtype?) -> String {
        switch type {
        case .beer, .spirit:
            let kind = subtype.flatMap { BeverageSubtype.allowed(for: type).contains($0) ? $0 : nil } ?? .other
            return "\(type.rawValue)-\(kind.rawValue)"
        case .wine, .cider, .sake, .other:
            return type.rawValue
        }
    }
}
