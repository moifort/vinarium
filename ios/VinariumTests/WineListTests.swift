import Foundation
import Testing

@testable import Vinarium

@MainActor
struct WineListTests {
    private struct Boom: Error {}

    private actor Calls {
        private(set) var count = 0
        @discardableResult func add() -> Int { count += 1; return count }
    }

    private nonisolated func wine(_ id: String, day: Double = 0, _ edit: (inout Wine) -> Void = { _ in }) -> Wine {
        var wine = Wine(id: id, name: id, createdAt: .distantPast, updatedAt: Date(timeIntervalSince1970: day * 86_400))
        edit(&wine)
        return wine
    }

    private func list(_ opening: WineListFilters, _ client: WineListClient) -> WineListViewModel {
        WineListViewModel(opening: opening, client: client, keepsSnapshots: false)
    }

    @Test func eachSortReadsOneWayAndLeavesTheUnknownLast() {
        let wines = [
            wine("none", day: 9),
            wine("cheap", day: 1) { $0.purchasePrice = 5; $0.vintage = 2020; $0.rating = 3; $0.region = "Rhône" },
            wine("dear", day: 2) { $0.purchasePrice = 500; $0.vintage = 1990; $0.rating = 5; $0.region = "Alsace" },
        ]
        #expect(WineSort.recent.sorted(wines).map(\.id) == ["none", "dear", "cheap"])
        #expect(WineSort.rating.sorted(wines).map(\.id) == ["dear", "cheap", "none"])
        #expect(WineSort.price.sorted(wines).map(\.id) == ["cheap", "dear", "none"])
        #expect(WineSort.vintage.sorted(wines).map(\.id) == ["dear", "cheap", "none"])
        #expect(WineSort.region.sorted(wines).map(\.id) == ["dear", "cheap", "none"])
    }

    @Test func unratedDrinksCloseTheListByWhatTheyWaitFor() {
        let wines = [
            wine("advice", day: 9) { $0.isRecommended = true },
            wine("kept", day: 8) { $0.isInCellar = true },
            wine("drunk", day: 1) { $0.consumedDate = .now },
            wine("rated") { $0.rating = 2 },
        ]
        let groups = WineSort.rating.groups(of: WineSort.rating.sorted(wines))
        #expect(groups.map { $0.wines.map(\.id) } == [["rated"], ["drunk"], ["kept"], ["advice"]])
        #expect(groups.first?.header == .stars(2))
    }

    @Test func pricesFallIntoThreeBands() {
        let wines = [29.0, 30, 100, 101].map { price in wine("\(price)") { $0.purchasePrice = price } } + [wine("none")]
        #expect(WineSort.price.groups(of: WineSort.price.sorted(wines)).map(\.wines.count) == [1, 2, 1, 1])
    }

    @Test func theTitleNamesTheFilter() {
        let whole = WineListFilters.all.title
        #expect(WineListFilters(scope: .domain("Domaine Roulot")).title == "Domaine Roulot")
        #expect(WineListFilters(scope: .card(.region("Alsace")), kind: .red).title == "Alsace")
        #expect(WineListFilters(kind: .red).title == whole)
        #expect(WineListFilters(kind: .cider).title == WinesShowcase.Kind.cider.name)
    }

    @Test func theMenuLightsUpForAViewOrASortOnly() {
        #expect(!WineListFilters(scope: .domain("x"), kind: .red).isMenuActive)
        #expect(WineListFilters.favorites.isMenuActive)
        #expect(WineListFilters(sort: .price).isMenuActive)
    }

    @Test func aRowSaysTheOneThingWorthKnowing() {
        func note(_ edit: (inout Wine) -> Void) -> WineListContent.Note? { WineListContent.Item(wine("a", edit)).note }
        #expect(note { $0.ownerName = "Marie"; $0.rating = 4 } == .owner("Marie"))
        #expect(note { $0.rating = 4; $0.isRecommended = true; $0.recommendedBy = "Paul" } == .stars(4))
        #expect(note { $0.consumedDate = .now; $0.isRecommended = true; $0.recommendedBy = "Paul" } == .toRate)
        #expect(note { $0.isRecommended = true; $0.recommendedBy = "Paul" } == .advice("Paul"))
        #expect(note { $0.isInCellar = true; $0.drinkUntil = 2030 } == .drinkBefore(2030))
        #expect(note { $0.drinkUntil = 2030 } == nil)
    }

    @Test func aWholeViewIsFilteredAndSortedWithoutAskingAgain() async {
        let asked = Calls()
        let wines = [wine("white") { $0.color = .white }, wine("red") { $0.color = .red; $0.rating = 3 }, wine("best") { $0.color = .red; $0.rating = 5 }]
        let model = list(.favorites, .init(page: { _, _, _, _ in throw Boom() }, whole: { _ in await asked.add(); return wines }))
        await model.load()
        model.filters.kind = .red
        model.filters.sort = .rating
        #expect(model.wines.map(\.id) == ["best", "red"])
        model.filters.kind = nil
        #expect(model.wines.map(\.id) == ["best", "red", "white"])
        #expect(await asked.count == 1)
    }

    @Test func theWholeListPagesOnTheServerAndKeepsItsOrder() async {
        let model = list(.all, .init(
            page: { _, _, _, after in
                after == nil
                    ? WinePage(items: [self.wine("b"), self.wine("a", day: 5)], hasMore: true)
                    : WinePage(items: [self.wine("c")], hasMore: false)
            },
            whole: { _ in throw Boom() }
        ))
        await model.load()
        #expect(model.wines.map(\.id) == ["b", "a"] && model.hasMore)
        await model.loadMore()
        #expect(model.wines.map(\.id) == ["b", "a", "c"] && !model.hasMore)
    }

    @Test func aFailureKeepsTheRowsAndSaysSoOnlyOverNothing() async {
        let fails = Calls()
        let model = list(.wishes, .init(
            page: { _, _, _, _ in throw Boom() },
            whole: { _ in
                if await fails.add() != 2 { throw Boom() }
                return [self.wine("a")]
            }
        ))
        await model.load()
        #expect(model.loadFailed && model.wines.isEmpty && !model.isLoading)
        await model.refresh()
        #expect(!model.loadFailed && model.wines.count == 1)
        await model.refresh()
        #expect(model.wines.count == 1)
    }

    @Test func anotherViewNeverShowsTheRowsOfTheOneBefore() async {
        let model = list(.favorites, .init(
            page: { _, _, _, _ in throw Boom() },
            whole: { $0 == .favorites ? [self.wine("loved")] : [self.wine("wished")] }
        ))
        await model.load()
        model.filters.scope = .wishes
        #expect(model.wines.isEmpty && model.isLoading)
        await model.load()
        #expect(model.wines.map(\.id) == ["wished"] && !model.isLoading)
    }

    @Test func aPageThatStartsOverReloadsTheListAtItsDepth() async throws {
        let limits = Limits()
        let model = list(.all, .init(
            page: { _, _, limit, after in
                await limits.add(limit)
                // "r30" was deleted elsewhere: the server answers from the top.
                if after == "r30" { return WinePage(items: self.rows(0...14), hasMore: true) }
                if after != nil { return WinePage(items: self.rows(16...30), hasMore: true) }
                return WinePage(items: self.rows(1...limit), hasMore: true)
            },
            whole: { _ in throw Boom() }
        ))
        await model.load()
        await model.loadMore()
        #expect(model.wines.count == 30)
        await model.loadMore()
        await model.load()
        #expect(model.wines.map(\.id) == rows(1...30).map(\.id) && model.hasMore)
        #expect(await limits.all.contains(30))
    }

    @Test func aNextPageThatFailedWaitsForAPull() async {
        let asked = Calls()
        let model = list(.all, .init(
            page: { _, _, _, after in
                guard after == nil else { await asked.add(); throw Boom() }
                return WinePage(items: self.rows(1...15), hasMore: true)
            },
            whole: { _ in throw Boom() }
        ))
        await model.load()
        await model.loadMore()
        #expect(model.loadMoreFailed && model.wines.count == 15)
        model.prefetchIfNeeded(for: "r15")
        try? await Task.sleep(for: .milliseconds(50))
        #expect(await asked.count == 1)
        await model.refresh()
        #expect(!model.loadMoreFailed)
    }

    @Test func anAnswerToAListSinceLeftIsTurnedDown() async {
        let gate = AsyncStream<Void>.makeStream()
        let model = list(.all, .init(
            page: { kind, _, _, _ in
                if kind == nil { for await _ in gate.stream { break } }
                return WinePage(items: [self.wine(kind == nil ? "late" : "red")], hasMore: false)
            },
            whole: { _ in throw Boom() }
        ))
        let first = Task { await model.load() }
        try? await Task.sleep(for: .milliseconds(20))
        model.filters.kind = .red
        await model.load()
        gate.continuation.yield()
        await first.value
        #expect(model.wines.map(\.id) == ["red"])
    }

    @Test func aRequestCutShortLeavesNoLoaderBehind() async {
        let model = list(.wishes, .init(
            page: { _, _, _, _ in throw Boom() }, whole: { _ in throw CancellationError() }
        ))
        await model.load()
        #expect(model.loadFailed && !model.isLoading)
    }

    @Test func aPriceOfZeroIsUnknown() {
        let sorted = WineSort.price.sorted([wine("free") { $0.purchasePrice = 0 }, wine("paid") { $0.purchasePrice = 12 }])
        #expect(sorted.map(\.id) == ["paid", "free"])
        #expect(WineSort.price.groups(of: sorted).count == 2)
    }

    private nonisolated func rows(_ range: ClosedRange<Int>) -> [Wine] { range.map { wine("r\($0)") } }
}

private actor Limits {
    private(set) var all: [Int] = []
    func add(_ limit: Int) { all.append(limit) }
}
