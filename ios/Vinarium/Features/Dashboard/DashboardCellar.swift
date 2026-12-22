import Foundation

struct DashboardCellar: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String?
    /// A cellar without slots: its bottles count, it has neither capacity nor free slots.
    var isOpen = false
    let inventory: Inventory
    /// Only present while the primary grid still uses the server's fallback dimensions.
    var pendingSetup: Setup?

    struct Setup: Identifiable, Codable, Equatable, Sendable {
        let id: String
        let rows: Int
        let cols: Int
        let zones: Int
    }

    enum WineGroup: String, CaseIterable, Codable, Sendable {
        case red, white, rosé, sparkling, unclassified
    }

    struct Inventory: Codable, Equatable, Sendable {
        var capacity = 0
        /// The slots a bottle fills.
        var occupied = 0
        /// The bottles of the cellars without slots, never set against the capacity.
        var slotless = 0
        var wines: [WineGroup: Int] = [:]
        var vintages: [Int: Int] = [:]

        var free: Int { max(0, capacity - occupied) }
        var wineCount: Int { wines.values.reduce(0, +) }

        static func combined(_ cellars: [DashboardCellar]) -> Self {
            cellars.reduce(into: Self()) { sum, cellar in
                sum.capacity += cellar.inventory.capacity
                sum.occupied += cellar.inventory.occupied
                sum.slotless += cellar.inventory.slotless
                sum.wines.merge(cellar.inventory.wines, uniquingKeysWith: +)
                sum.vintages.merge(cellar.inventory.vintages, uniquingKeysWith: +)
            }
        }
    }
}
