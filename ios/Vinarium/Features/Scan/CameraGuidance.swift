import Foundation
import Observation

/// What the camera says about the picture it is about to take, one thing at a time.
nonisolated enum CameraGuidance: Equatable, Sendable {
    /// Nothing sharp in the frame yet.
    case framing
    case tooDark
    case glare
    case moving
    case ready
}

/// Shared by the camera, which writes it, and the controls drawn over it.
@MainActor @Observable
final class CameraState {
    var guidance: CameraGuidance = .framing
    var hasTorch = false
    var torchOn = false
    /// From the tap on the shutter to the photo.
    var isShooting = false
}

/// One look at the part of the image where the label stands.
nonisolated struct CameraReading: Sendable {
    /// Light on the scene, in exposure value at ISO 100: unlike the brightness of
    /// the image, it does not mistake a dark bottle for a dark room.
    var light: Double
    /// Share of burnt out pixels.
    var burnt: Double
    /// Share of pixels standing on a crisp edge.
    var edges: Double
    /// Mean change since the last look, in grey levels.
    var change: Double
    var isFocusing: Bool

    var guidance: CameraGuidance {
        if light < 3 { return .tooDark }
        if change > 9 { return .moving }
        if burnt > 0.06 { return .glare }
        return edges > 0.012 && !isFocusing ? .ready : .framing
    }
}

/// Keeps the message from flickering: a new one shows once it held.
nonisolated struct CameraGuide: Sendable {
    private(set) var shown: CameraGuidance = .framing
    private var pending: CameraGuidance = .framing
    private var held = 0

    mutating func read(_ guidance: CameraGuidance) -> CameraGuidance {
        held = guidance == pending ? held + 1 : 1
        pending = guidance
        if held >= (shown == .ready ? 3 : 2) { shown = guidance }
        return shown
    }
}

/// Reads the brightness plane of a frame, a few times a second, on the phone.
nonisolated struct FrameMeter: Sendable {
    private static let gridSide = 24
    private var grid: [Int] = []

    /// `region` is normalized to the frame. Nil when it falls outside.
    mutating func measure(
        _ luma: UnsafePointer<UInt8>, width: Int, height: Int, bytesPerRow: Int,
        region: CGRect, light: Double, isFocusing: Bool
    ) -> CameraReading? {
        let area = region.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard !area.isNull else { return nil }
        let x0 = max(2, Int(area.minX * CGFloat(width))), x1 = min(width - 2, Int(area.maxX * CGFloat(width)))
        let y0 = max(2, Int(area.minY * CGFloat(height))), y1 = min(height - 2, Int(area.maxY * CGFloat(height)))
        let side = Self.gridSide
        guard x1 - x0 > side * 2, y1 - y0 > side * 2 else { return nil }

        var count = 0, burnt = 0, edges = 0
        var sums = [Int](repeating: 0, count: side * side)
        var counts = sums
        for y in stride(from: y0, to: y1, by: 3) {
            let row = (y - y0) * side / (y1 - y0) * side
            for x in stride(from: x0, to: x1, by: 3) {
                let i = y * bytesPerRow + x
                let value = Int(luma[i])
                count += 1
                if value >= 250 { burnt += 1 }
                // Two pixels away: a video frame is softened by its own scaling.
                let around = Int(luma[i - 2]) + Int(luma[i + 2])
                    + Int(luma[i - 2 * bytesPerRow]) + Int(luma[i + 2 * bytesPerRow])
                if abs(4 * value - around) >= 72 { edges += 1 }
                let cell = row + (x - x0) * side / (x1 - x0)
                sums[cell] += value
                counts[cell] += 1
            }
        }
        let means = zip(sums, counts).map { $0 / max($1, 1) }
        let change = grid.isEmpty
            ? 0 : Double(zip(means, grid).reduce(0) { $0 + abs($1.0 - $1.1) }) / Double(means.count)
        grid = means
        return CameraReading(
            light: light,
            burnt: Double(burnt) / Double(count),
            edges: Double(edges) / Double(count),
            change: change,
            isFocusing: isFocusing
        )
    }
}
