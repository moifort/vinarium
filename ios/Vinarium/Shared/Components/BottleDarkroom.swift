import SwiftUI
import UIKit

/// A bottle asked for by a screen: the wine, its words and the size it shows at.
struct BottleOrder: Hashable {
    let style: BottleArtwork.Style
    let text: BottleArtwork.LabelText
    let legible: Bool
    let height: CGFloat
    let displayScale: CGFloat

    /// Close sizes share one picture, so the home (240 pt) and a wine's page (292 pt) never
    /// develop the same bottle twice during the push.
    init(style: BottleArtwork.Style, text: BottleArtwork.LabelText, legible: Bool, height: CGFloat, displayScale: CGFloat) {
        self.style = style
        self.text = text
        self.legible = legible
        self.height = [120, 210, 300].first { height <= $0 } ?? height.rounded()
        self.displayScale = max(1, displayScale.rounded())
    }

    /// Pixels in a unit of the drawing.
    var density: CGFloat { height / 300 * displayScale }

    @MainActor var shot: BottleShot { BottleArtwork.shot(style: style, text: text, legible: legible, density: density) }

    /// The crop of a label counts by its fingerprint, not by its bytes.
    static func == (a: Self, b: Self) -> Bool {
        a.height == b.height && a.legible == b.legible && a.displayScale == b.displayScale
            && a.text == b.text && a.style.bitmapKey == b.style.bitmapKey
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(style.bitmapKey)
        hasher.combine(text)
        hasher.combine(legible)
        hasher.combine(height)
        hasher.combine(displayScale)
    }
}

/// Where bottles are developed, one at a time and away from the main thread: a cave asks for
/// dozens at once, and each one keeps several cores of the phone busy. Only its papers are
/// drawn on the main thread, a millisecond or two, right before its turn.
@MainActor
enum BottleDarkroom {
    private final class Key: NSObject {
        let order: BottleOrder
        init(_ order: BottleOrder) { self.order = order }
        override var hash: Int { order.hashValue }
        override func isEqual(_ object: Any?) -> Bool { (object as? Key)?.order == order }
    }

    private static let pictures: NSCache<Key, UIImage> = {
        let cache = NSCache<Key, UIImage>()
        cache.countLimit = 300
        cache.totalCostLimit = 128 * 1024 * 1024
        return cache
    }()

    private static var isBusy = false
    private static var waiting: [CheckedContinuation<Void, Never>] = []

    /// The bottle, when it is already developed.
    static func picture(of order: BottleOrder) -> UIImage? { pictures.object(forKey: Key(order)) }

    /// The labels belong to the account that leaves.
    static func clear() { pictures.removeAllObjects() }

    /// Waits for the bottle's turn. A view gone meanwhile gives its turn away. `keep` is off
    /// for a picture that is only drawn into another one, `isDone` then says whether that one
    /// was made while this order waited.
    static func develop(_ order: BottleOrder, keep: Bool = true, unless isDone: () -> Bool = { false }) async -> UIImage? {
        if let picture = picture(of: order) { return picture }
        if isBusy { await withCheckedContinuation { waiting.append($0) } }
        isBusy = true
        defer {
            if waiting.isEmpty { isBusy = false } else { waiting.removeFirst().resume() }
        }
        guard !Task.isCancelled, !isDone() else { return nil }
        // Another view of the same wine may have been served first.
        if let picture = picture(of: order) { return picture }
        let shot = order.shot
        let developed = await Task.detached(priority: .userInitiated) { shot.develop() }.value
        guard let developed else { return nil }
        let picture = UIImage(cgImage: developed, scale: order.displayScale, orientation: .up)
        if keep { pictures.setObject(picture, forKey: Key(order), cost: developed.bytesPerRow * developed.height) }
        return picture
    }
}
