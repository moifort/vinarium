import CoreGraphics
import Foundation
import ImageIO

/// The bottles the app was given to photograph: for each outline, one grey sheet holding what
/// light does in that glass, traced once by a renderer. How far it travels in the glass and in
/// the drink, what the outside mirrors, what comes back from inside, how a paper or a gilding
/// laid there is lit. Colours are not in the sheets: `BottlePhotograph` adds them.
struct BottleGlassware: Decodable, Sendable {
    /// Lengths in millimetres, heights counted from the mouth.
    struct Model: Decodable, Sendable {
        let height: Float
        let radius: Float
        let neck: Float
        /// Where the neck starts to widen, where the body reaches its width.
        let shoulder: [Float]
        /// Half the width of the picture.
        let half: Float
        /// How far down the foil was photographed.
        let foil: Float?
        let tiles: [String: [Int]]

        /// The pixels of a layer, at a share of the size it was photographed at.
        func size(at share: Float) -> (width: Int, height: Int)? {
            tiles["a"].map { (Int((Float($0[2]) * share).rounded()), Int((Float($0[3]) * share).rounded())) }
        }
    }

    struct Closure: Decodable, Sendable {
        let rect: [Int]
        /// How far the picture goes above the mouth and below it.
        let over: Float
        let bottom: Float
        let half: Float
    }

    /// Pixels in a millimetre.
    let density: Float
    /// The brightest value a layer holds.
    let scales: [String: Float]
    let bottles: [String: Model]
    let closures: [String: Closure]
    /// Half the width of the neck the closures were photographed on.
    let closureNeck: Float

    /// The room left above the mouth and under the foot of every picture, in millimetres.
    static let margin: Float = 2

    static let shipped: BottleGlassware? = {
        guard let url = Bundle.main.url(forResource: "glassware", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }()

    // MARK: Sheets

    final class Sheet: Sendable {
        let pixels: BottlePixels
        init(_ pixels: BottlePixels) { self.pixels = pixels }
    }

    /// Decoded sheets, a few megabytes each. NSCache is safe from any thread.
    nonisolated(unsafe) private static let sheets: NSCache<NSString, Sheet> = {
        let cache = NSCache<NSString, Sheet>()
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    /// A resource by its name: `glass-<outline>`, or a drink photographed whole.
    static func sheet(_ name: String) -> Sheet? {
        if let hit = sheets.object(forKey: name as NSString) { return hit }
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let pixels = BottlePixels(image) else { return nil }
        let sheet = Sheet(pixels)
        sheets.setObject(sheet, forKey: name as NSString, cost: pixels.width * pixels.height * 4)
        return sheet
    }

    func sheet(of model: String) -> Sheet? { Self.sheet("glass-\(model)") }

    /// One layer of a bottle at the size asked for, its values back from the square root they
    /// are kept as.
    func layer(_ name: String, of model: Model, in sheet: Sheet, width: Int, height: Int) -> BottlePlate {
        guard let rect = model.tiles[name] else { return BottlePlate(width: width, height: height) }
        let kept = sheet.pixels.channel(1, x: rect[0], y: rect[1], width: rect[2], height: rect[3]).scaled(width: width, height: height)
        guard name != "a", name != "f" else { return kept.clipped(0...1) }
        return kept * kept * (scales[name] ?? 1)
    }
}
