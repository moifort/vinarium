import XCTest
@testable import Vinarium

/// A bottle's picture is found again at the next launch by what its order prints.
@MainActor
final class BottlePrintsTests: XCTestCase {
    private func order(
        vintage: Int = 2015, height: CGFloat = 204, name: String = "Pavillon Rouge", type: BeverageType = .wine, isScanned: Bool = true
    ) -> BottleOrder {
        let traits = BottleArtwork.LabelTraits(paper: 0xF7EAC9, ink: 0x352119, typeface: .garalde, bottleShape: .provence)
        return BottleOrder(
            style: .of(id: "wine-1", beverageType: type, subtype: nil, color: type == .wine ? .red : nil, traits: isScanned ? traits : nil, vintage: vintage, year: 2026),
            text: .init(producer: "Château Margaux", name: name, vintage: vintage, appellation: "Margaux", classification: nil, kind: nil),
            legible: true, height: height, displayScale: 3
        )
    }

    func testTheNameOutlivesALaunch() {
        for order in [order(), order(isScanned: false), order(type: .beer, isScanned: false)] {
            XCTAssertEqual(BottlePrints.name(of: order), BottlePrints.name(of: order))
            // A type or an object printed by its address would change its name at every launch.
            let printed = String(describing: order)
            XCTAssertFalse(printed.contains("unknown context") || printed.contains("0x"), printed)
        }
    }

    func testAnotherBottleHasAnotherName() {
        let names = [order(), order(vintage: 2016), order(height: 120), order(name: "Margaux"), order(isScanned: false)].map(BottlePrints.name)
        XCTAssertEqual(Set(names).count, names.count)
    }

    func testAPictureIsFoundAgainUntilItsAccountLeaves() async throws {
        let order = order(name: UUID().uuidString)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 20)).image { $0.fill(CGRect(x: 0, y: 0, width: 5, height: 5)) }
        let missing = await BottlePrints.find(order, scale: 3)
        XCTAssertNil(missing)

        BottlePrints.keep(image, for: order, account: BottlePrints.account)
        var found: UIImage?
        for _ in 0..<100 where found == nil {
            try await Task.sleep(for: .milliseconds(20))
            found = await BottlePrints.find(order, scale: image.scale)
        }
        XCTAssertEqual(found?.size, image.size)

        let left = BottlePrints.account
        BottlePrints.clear()
        BottlePrints.keep(image, for: order, account: left)
        try await Task.sleep(for: .milliseconds(200))
        let gone = await BottlePrints.find(order, scale: 3)
        XCTAssertNil(gone)
    }
}
