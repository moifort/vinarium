import Foundation

struct DashboardCellar: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String?
    let inventory: Inventory

    enum WineGroup: String, CaseIterable, Codable, Sendable {
        case red, white, rosé, sparkling, unclassified
    }

    struct Inventory: Codable, Equatable, Sendable {
        var capacity = 0
        var occupied = 0
        var wines: [WineGroup: Int] = [:]
        var vintages: [Int: Int] = [:]

        var free: Int { max(0, capacity - occupied) }
        var wineCount: Int { wines.values.reduce(0, +) }

        static func combined(_ cellars: [DashboardCellar]) -> Self {
            cellars.reduce(into: Self()) { sum, cellar in
                sum.capacity += cellar.inventory.capacity
                sum.occupied += cellar.inventory.occupied
                sum.wines.merge(cellar.inventory.wines, uniquingKeysWith: +)
                sum.vintages.merge(cellar.inventory.vintages, uniquingKeysWith: +)
            }
        }
    }
}
