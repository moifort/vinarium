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

    /// What the free slots' tile opens for the cellar selected, nil for all of them. Only the
    /// free slots show when there are some beside a bottle, as the cave itself offers it.
    static func caveOpening(selected: DashboardCellar?, inventory: Inventory) -> CaveOpening {
        CaveOpening(
            cellarId: selected?.id,
            freeOnly: selected?.isOpen != true && inventory.occupied > 0 && inventory.free > 0
        )
    }

    /// Every bottle is in exactly one group.
    enum BottleGroup: String, CaseIterable, Codable, Sendable {
        case red, white, rosé, sparkling, unclassified, spirits, beers, others

        /// The four wines a cellar of wines always lists, even at zero.
        static let mainWines: [Self] = [.red, .white, .rosé, .sparkling]

        var isWine: Bool { Self.mainWines.contains(self) || self == .unclassified }
    }

    /// A line of the legend, and its arc on the ring.
    struct LegendRow: Hashable, Sendable {
        /// A cellar without wine shows at most this many rows, what its neighbours hold.
        static let maxDetailed = 5

        enum Slot: Hashable, Sendable {
            case group(BottleGroup)
            /// The kinds of one group, coloured by rank.
            case kind(BottleGroup, rank: Int)
            case otherKinds(BottleGroup)

            /// Every place on the ring, in order: an arc keeps its place from a cellar to the next.
            static let ring: [Self] = BottleGroup.allCases.flatMap { group -> [Self] in
                guard group == .spirits || group == .beers else { return [.group(group)] }
                return [.group(group)] + (1..<maxDetailed).map { .kind(group, rank: $0) } + [.otherKinds(group)]
            }

            /// Its place on the ring. The first kind takes its group's: from a cellar to the
            /// next, the group's arc splits into its kinds instead of closing.
            var arc: Self {
                if case .kind(let group, rank: 0) = self { .group(group) } else { self }
            }
        }

        let slot: Slot
        var kind: BeverageSubtype?
        let count: Int
    }

    struct Inventory: Codable, Equatable, Sendable {
        var capacity = 0
        /// The slots a bottle fills.
        var occupied = 0
        /// The bottles of the cellars without slots, never set against the capacity.
        var slotless = 0
        var bottles: [BottleGroup: Int] = [:]
        /// How many of the spirits and beers are of each known kind.
        var kinds: [BeverageSubtype: Int] = [:]
        var vintages: [Int: Int] = [:]
        /// When the newest bottle joined the collection; a move keeps that date.
        var lastAddedAt: Date?

        var free: Int { max(0, capacity - occupied) }
        var bottleCount: Int { bottles.values.reduce(0, +) }

        /// The main wines, then what the cellar holds of the rest. Without any wine the
        /// legend has room: it tells the spirits apart by kind, or the beers when alone.
        var legend: [LegendRow] {
            let held = BottleGroup.allCases.filter { bottles[$0, default: 0] > 0 }
            let detailed: BottleGroup? = held.contains(where: \.isWine)
                ? nil : [.spirits, .beers].first(where: held.contains)
            return BottleGroup.allCases.flatMap { group -> [LegendRow] in
                let count = bottles[group, default: 0]
                if group == detailed {
                    return detail(of: group, count: count, rows: LegendRow.maxDetailed - (held.count - 1))
                }
                let listsWines = held.isEmpty || held.contains(where: \.isWine)
                guard count > 0 || (listsWines && BottleGroup.mainWines.contains(group)) else { return [] }
                return [LegendRow(slot: .group(group), count: count)]
            }
        }

        /// The kinds of a group, the most bottles first, and one row for those that do not
        /// fit or whose kind is unknown. No known kind at all leaves the group whole.
        private func detail(of group: BottleGroup, count: Int, rows: Int) -> [LegendRow] {
            let type: BeverageType = group == .beers ? .beer : .spirit
            var known = BeverageSubtype.allowed(for: type).enumerated()
                .map { (order: $0.offset, kind: $0.element, count: kinds[$0.element, default: 0]) }
                .filter { $0.kind != .other && $0.count > 0 }
                .sorted { ($1.count, $0.order) < ($0.count, $1.order) }
            guard !known.isEmpty else { return [LegendRow(slot: .group(group), count: count)] }
            let hasUnknown = known.reduce(0) { $0 + $1.count } < count
            if known.count + (hasUnknown ? 1 : 0) > rows { known = Array(known.prefix(rows - 1)) }
            let rest = count - known.reduce(0) { $0 + $1.count }
            return known.enumerated().map { rank, item in
                LegendRow(slot: .kind(group, rank: rank), kind: item.kind, count: item.count)
            } + (rest > 0 ? [LegendRow(slot: .otherKinds(group), count: rest)] : [])
        }

        static func combined(_ cellars: [DashboardCellar]) -> Self {
            cellars.reduce(into: Self()) { sum, cellar in
                sum.capacity += cellar.inventory.capacity
                sum.occupied += cellar.inventory.occupied
                sum.slotless += cellar.inventory.slotless
                sum.bottles.merge(cellar.inventory.bottles, uniquingKeysWith: +)
                sum.kinds.merge(cellar.inventory.kinds, uniquingKeysWith: +)
                sum.vintages.merge(cellar.inventory.vintages, uniquingKeysWith: +)
                sum.lastAddedAt = [sum.lastAddedAt, cellar.inventory.lastAddedAt].compactMap(\.self).max()
            }
        }
    }
}
