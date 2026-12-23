import Testing

@testable import Vinarium

struct DashboardLegendTests {
    private typealias Row = DashboardCellar.LegendRow

    @Test func wineCellarKeepsItsFamilies() {
        let inventory = DashboardCellar.Inventory(bottles: [.red: 3, .spirits: 4], kinds: [.whisky: 4])
        #expect(inventory.legend == [
            Row(slot: .group(.red), count: 3), Row(slot: .group(.white), count: 0),
            Row(slot: .group(.rosé), count: 0), Row(slot: .group(.sparkling), count: 0),
            Row(slot: .group(.spirits), count: 4),
        ])
    }

    @Test func spiritsAloneSplitByKindMostFirst() {
        let inventory = DashboardCellar.Inventory(bottles: [.spirits: 5], kinds: [.rum: 1, .gin: 1, .whisky: 2])
        #expect(inventory.legend == [
            Row(slot: .kind(.spirits, rank: 0), kind: .whisky, count: 2),
            Row(slot: .kind(.spirits, rank: 1), kind: .rum, count: 1),
            Row(slot: .kind(.spirits, rank: 2), kind: .gin, count: 1),
            Row(slot: .otherKinds(.spirits), count: 1),
        ])
    }

    @Test func firstKindTakesItsGroupsArc() {
        #expect(Row.Slot.kind(.spirits, rank: 0).arc == .group(.spirits))
        #expect(Set(Row.Slot.ring).count == Row.Slot.ring.count)
    }

    @Test func noKnownKindLeavesTheGroupWhole() {
        let inventory = DashboardCellar.Inventory(bottles: [.spirits: 4])
        #expect(inventory.legend == [Row(slot: .group(.spirits), count: 4)])
    }

    @Test func beersSplitOnlyWithoutSpirits() {
        let kinds: [BeverageSubtype: Int] = [.whisky: 4, .ipa: 2]
        #expect(DashboardCellar.Inventory(bottles: [.beers: 2], kinds: kinds).legend
            == [Row(slot: .kind(.beers, rank: 0), kind: .ipa, count: 2)])
        #expect(DashboardCellar.Inventory(bottles: [.spirits: 4, .beers: 2], kinds: kinds).legend.map(\.slot)
            == [.kind(.spirits, rank: 0), .group(.beers)])
    }

    @Test(arguments: [[:], [.beers: 1], [.beers: 1, .others: 1]] as [[DashboardCellar.BottleGroup: Int]])
    func neverMoreThanFiveRowsAndEveryBottleCounted(others: [DashboardCellar.BottleGroup: Int]) {
        let inventory = DashboardCellar.Inventory(
            bottles: others.merging([.spirits: 14]) { $1 },
            kinds: [.whisky: 5, .rum: 3, .gin: 2, .cognac: 1, .vodka: 1, .armagnac: 1, .liqueur: 1]
        )
        #expect(inventory.legend.count == Row.maxDetailed)
        #expect(inventory.legend.reduce(0) { $0 + $1.count } == inventory.bottleCount)
        #expect(inventory.legend.allSatisfy { Row.Slot.ring.contains($0.slot.arc) })
    }
}
