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

    /// Every bottle is in exactly one group.
    enum BottleGroup: String, CaseIterable, Codable, Sendable {
        case red, white, rosé, sparkling, unclassified, spirits, beers, others

        /// The four wines the legend always lists, even at zero.
        static let mainWines: [Self] = [.red, .white, .rosé, .sparkling]

        var isWine: Bool { Self.mainWines.contains(self) || self == .unclassified }
    }

    struct Inventory: Codable, Equatable, Sendable {
        var capacity = 0
        /// The slots a bottle fills.
        var occupied = 0
        /// The bottles of the cellars without slots, never set against the capacity.
        var slotless = 0
        var bottles: [BottleGroup: Int] = [:]
        var vintages: [Int: Int] = [:]
        /// When the newest bottle joined the collection; a move keeps that date.
        var lastAddedAt: Date?

        var free: Int { max(0, capacity - occupied) }
        var bottleCount: Int { bottles.values.reduce(0, +) }

        /// The main wines, then what the cellar holds of the rest. A cellar of other
        /// drinks alone lists no wine: four zeros would say nothing.
        var legend: [BottleGroup] {
            let held = BottleGroup.allCases.filter { bottles[$0, default: 0] > 0 }
            let listsWines = held.isEmpty || held.contains(where: \.isWine)
            return BottleGroup.allCases.filter {
                held.contains($0) || (listsWines && BottleGroup.mainWines.contains($0))
            }
        }

        static func combined(_ cellars: [DashboardCellar]) -> Self {
            cellars.reduce(into: Self()) { sum, cellar in
                sum.capacity += cellar.inventory.capacity
                sum.occupied += cellar.inventory.occupied
                sum.slotless += cellar.inventory.slotless
                sum.bottles.merge(cellar.inventory.bottles, uniquingKeysWith: +)
                sum.vintages.merge(cellar.inventory.vintages, uniquingKeysWith: +)
                sum.lastAddedAt = [sum.lastAddedAt, cellar.inventory.lastAddedAt].compactMap(\.self).max()
            }
        }
    }
}
