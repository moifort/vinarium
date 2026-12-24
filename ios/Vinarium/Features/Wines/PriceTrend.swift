import Foundation

/// A bottle's price since it was added: what it cost at entry, then one market
/// reading a month, oldest first. The server gives none while there is nothing to
/// compare (a beer, a bottle gone, no second price yet).
struct PriceTrend: Codable, Equatable, Sendable {
    struct Point: Codable, Equatable, Sendable {
        /// In euros.
        let price: Double
        let date: Date
    }

    enum Direction { case up, down, flat }

    let points: [Point]
    let entry: Point
    let current: Point

    init?(points: [Point]) {
        guard points.count > 1, let entry = points.first, let current = points.last, entry.price > 0 else { return nil }
        self.points = points
        self.entry = entry
        self.current = current
    }

    /// 0.42 for a bottle worth 42 % more than at entry.
    var change: Double { current.price / entry.price - 1 }

    /// Under ten percent the price has not moved: the shops found from one month to the next
    /// make it vary that much by themselves.
    var direction: Direction { Self.direction(of: change) }

    static func direction(of change: Double) -> Direction {
        change > 0.10 ? .up : change < -0.10 ? .down : .flat
    }

    /// "+42%", "−16%", or "Stable".
    static func label(for change: Double) -> String {
        guard direction(of: change) != .flat else { return String(localized: "Stable") }
        let percent = Int((abs(change) * 100).rounded()).formatted()
        return "\(change > 0 ? "+" : "−")\(percent)%"
    }
}
