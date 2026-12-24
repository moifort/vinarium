import Foundation

/// The non-wine catalogue. Bottle templates contain the glass and blank paper;
/// the app writes the actual name and localized kind. The scenery illustrates
/// a style, never supplying a region or country to the drink's data.
struct BeverageArtwork: Decodable, Sendable {
    struct Landscape: Decodable, Hashable, Sendable {
        let file: String
        let sky: String
        let ground: String
    }

    /// Measurements in the 160 × 300 drawing space, before scaling for display.
    struct Bottle: Decodable, Hashable, Sendable {
        let file: String
        let ink: String
        /// The dot beside the origin; nil keeps the drink's own tint.
        let swatch: String?
        /// The middle of the room left for the name, which wraps on as many lines as fit.
        let nameY: CGFloat
        let nameHeight: CGFloat
        let kindY: CGFloat
        let width: CGFloat
        let nameSize: CGFloat
        let kindSize: CGFloat
        let glassWidth: CGFloat
        let baseY: CGFloat
        /// The middle of the paper, which cropped cards are framed on.
        let labelY: CGFloat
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
