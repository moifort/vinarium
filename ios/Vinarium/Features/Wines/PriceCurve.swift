import SwiftUI

/// The line of a price history: where each reading falls in a frame, and the smooth
/// path through them. It never rises above a peak nor dips under a trough the
/// readings do not have.
enum PriceCurve {
    /// Readings placed by their date between the ends of `x`, by their price between
    /// those of `y` (its top first). A small move stays small: the scale covers a
    /// quarter of the entry price at least.
    static func points(_ trend: PriceTrend, x: ClosedRange<CGFloat>, y: ClosedRange<CGFloat>) -> [CGPoint] {
        let prices = trend.points.map(\.price)
        var low = prices.min() ?? 0, high = prices.max() ?? 0
        let padding = max(0, trend.entry.price * 0.25 - (high - low)) / 2
        low -= padding
        high += padding
        let span = trend.current.date.timeIntervalSince(trend.entry.date)
        return trend.points.enumerated().map { index, point in
            let progress = span > 0
                ? point.date.timeIntervalSince(trend.entry.date) / span
                : Double(index) / Double(trend.points.count - 1)
            return CGPoint(
                x: x.lowerBound + (x.upperBound - x.lowerBound) * progress,
                y: y.lowerBound + (y.upperBound - y.lowerBound) * (high - point.price) / (high - low)
            )
        }
    }

    static func line(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        let slopes = zip(points, points.dropFirst()).map { from, to in
            to.x > from.x ? (to.y - from.y) / (to.x - from.x) : 0
        }
        let tangents = points.indices.map { index -> CGFloat in
            guard index > 0 else { return slopes.first ?? 0 }
            guard index < slopes.count else { return slopes.last ?? 0 }
            let (before, after) = (slopes[index - 1], slopes[index])
            guard before * after > 0 else { return 0 }
            return 2 * before * after / (before + after)
        }
        for index in points.indices.dropFirst() {
            let (from, to) = (points[index - 1], points[index])
            let third = (to.x - from.x) / 3
            path.addCurve(
                to: to,
                control1: CGPoint(x: from.x + third, y: from.y + tangents[index - 1] * third),
                control2: CGPoint(x: to.x - third, y: to.y - tangents[index] * third)
            )
        }
        return path
    }
}

extension PriceTrend.Direction {
    var tint: Color {
        switch self {
        case .up: Color(light: 0x1D7A4C, dark: 0x4FD08F)
        case .down: Color(light: 0xC03642, dark: 0xFF7D85)
        case .flat: Color(light: 0x6B6B72, dark: 0xA3A3AB)
        }
    }
}
