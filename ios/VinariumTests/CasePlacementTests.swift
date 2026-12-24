import XCTest
@testable import Vinarium

@MainActor
final class CasePlacementTests: XCTestCase {
    private struct Refused: Error {}

    private struct Call: Equatable {
        let bottle: String
        let spot: BottleSpot
        let isMove: Bool
    }

    private actor Server {
        private(set) var calls: [Call] = []
        private var refused: String?
        func refuseOnce(_ bottle: String) { refused = bottle }
        func place(_ call: Call) throws {
            if refused == call.bottle {
                refused = nil
                throw Refused()
            }
            calls.append(call)
        }
    }

    private static let main = CellarSummary.withCupboard[0]
    private static let beside = BottleSpot.beside(cellarId: main.id)

    /// A loose bottle, a case of `size`, then another loose bottle.
    private static func batch(case size: Int = 3) -> [BottleToPlace] {
        func bottle(_ id: String, line: Int, cases: Int = 0) -> BottleToPlace {
            BottleToPlace(
                id: id, line: line, producer: nil, details: "", look: WineSheetPreview(id: id, name: id), cases: cases
            )
        }
        return [bottle("first", line: 0)] + (0 ..< size).map { bottle("case-\($0)", line: 1, cases: 1) }
            + [bottle("last", line: 2)]
    }

    private func placement(
        _ bottles: [BottleToPlace], plan: CellarSlots = .preview, server: Server
    ) async -> BottlePlacementViewModel {
        var client = BottleScanClient.preview
        client.plan = { id in
            id == CellarSummary.cupboard.id
                ? CellarSlots(cellars: plan.cellars, isOpen: true, rows: 1, columns: 1, occupied: []) : plan
        }
        client.place = { try await server.place(Call(bottle: $0, spot: $1, isMove: $2)) }
        let model = BottlePlacementViewModel(bottles: bottles, cellarId: nil, client: client)
        await model.load()
        return model
    }

    func testACaseGoesWholeBesideTheSlots() async {
        let server = Server()
        let model = await placement(Self.batch(), server: server)
        XCTAssertFalse(model.isWhole)
        await model.place()
        XCTAssertTrue(model.isWhole)
        XCTAssertEqual(model.group, 1 ..< 4)
        let taken = model.plan?.occupied
        await model.place()
        XCTAssertEqual(model.plan?.occupied, taken)
        XCTAssertEqual(model.current?.id, "last")
        let calls = await server.calls
        XCTAssertEqual(calls.dropFirst(), (0 ..< 3).map { Call(bottle: "case-\($0)", spot: Self.beside, isMove: false) }[...])

        model.skip()
        XCTAssertTrue(model.isFinished)
        let wine = model.placedWines[1]
        XCTAssertEqual(wine.cases, 1)
        XCTAssertTrue(wine.placements.count == 3 && wine.placements.allSatisfy(\.inCase))
    }

    func testAFullCellarStillTakesACase() async {
        let full = CellarSlots(cellars: CellarSummary.withCupboard, isOpen: false, rows: 1, columns: 1, occupied: ["A1"])
        let model = await placement(Array(Self.batch()[1 ... 3]), plan: full, server: Server())
        XCTAssertTrue(model.isWhole)
        XCTAssertFalse(model.canUnpack)
        await model.place()
        XCTAssertTrue(model.isFinished)
        XCTAssertEqual(model.placements.count, 3)
    }

    func testAFailureHalfwayIsFinishedByTheRetry() async {
        let server = Server()
        await server.refuseOnce("case-1")
        let model = await placement(Array(Self.batch()[1 ... 3]), server: server)
        await model.place()
        XCTAssertTrue(model.placeFailed)
        XCTAssertFalse(model.isFinished)
        XCTAssertEqual(model.group, 0 ..< 3)
        await model.place()
        XCTAssertTrue(model.isFinished)
        let calls = await server.calls
        XCTAssertEqual(calls.map(\.bottle), ["case-0", "case-1", "case-2"])
        XCTAssertFalse(calls.contains(where: \.isMove))
    }

    func testGoingBackReturnsToTheWholeCaseAndMovesIt() async {
        let server = Server()
        let model = await placement(Self.batch(), server: server)
        model.skip()
        await model.place()
        await model.back()
        XCTAssertEqual(model.group, 1 ..< 4)
        await model.show(cellar: CellarSummary.cupboard.id)
        await model.place()
        let calls = await server.calls
        XCTAssertEqual(calls.suffix(3).map(\.isMove), [true, true, true])
        XCTAssertEqual(calls.last?.spot, .open(cellarId: CellarSummary.cupboard.id))
    }

    func testAnEmptiedCaseTakesSlotsAndTheRestCanStayInIt() async throws {
        let model = await placement(Self.batch(), server: Server())
        model.skip()
        model.unpack()
        XCTAssertEqual(model.group, 1 ..< 2)
        XCTAssertTrue(model.canRepack)
        await model.place()
        XCTAssertEqual(model.current?.id, "case-1")
        model.repack()
        XCTAssertEqual(model.group, 2 ..< 4)
        await model.place()
        XCTAssertEqual(model.placedWines[1].placements.map(\.inCase), [false, true, true])

        // Back over the case, then over the bottle that left it, then over the first one.
        await model.back()
        XCTAssertEqual(model.group, 2 ..< 4)
        await model.back()
        XCTAssertEqual(model.group, 1 ..< 2)
        XCTAssertEqual(model.selected, "A2")
        await model.back()
        XCTAssertEqual(model.index, 0)
    }

    func testACaseLeftForLaterWaitsWhole() async {
        let model = await placement(Self.batch(), server: Server())
        model.skip()
        model.skip()
        XCTAssertEqual(model.current?.id, "last")
        XCTAssertTrue(model.placements.isEmpty)
    }
}
