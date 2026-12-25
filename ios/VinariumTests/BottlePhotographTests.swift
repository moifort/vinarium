import XCTest
@testable import Vinarium

/// A bottle whose photograph cannot be developed is an empty space on a card: every outline,
/// closure and drink the app can ask for has to have its pictures in the bundle.
@MainActor
final class BottlePhotographTests: XCTestCase {
    private typealias Traits = BottleArtwork.LabelTraits

    private let text = BottleArtwork.LabelText(
        producer: "Domaine Tempier", name: "Bandol", vintage: 2023, appellation: "Bandol", classification: nil, kind: nil
    )

    private func traits(_ change: (inout Traits) -> Void = { _ in }) -> Traits {
        var traits = Traits(paper: 0xF7EAC9, ink: 0x352119, typeface: .garalde)
        change(&traits)
        return traits
    }

    private func picture(_ style: BottleArtwork.Style, legible: Bool = false) -> CGImage? {
        BottleArtwork.shot(style: style, text: text, legible: legible, density: 0.5).develop()
    }

    private func scan(_ type: BeverageType = .wine, _ change: (inout Traits) -> Void) -> BottleArtwork.Style {
        .of(id: "scan", beverageType: type, subtype: nil, color: type == .wine ? .red : nil, traits: traits(change))
    }

    func testEveryOutlineWasPhotographed() throws {
        let ware = try XCTUnwrap(BottleGlassware.shipped)
        for contour in BottleContour.allCases {
            XCTAssertNotNil(ware.bottles[contour.rawValue], contour.rawValue)
            XCTAssertNotNil(ware.sheet(of: contour.rawValue), contour.rawValue)
        }
    }

    func testEverySheetHoldsWhatIsReadInIt() throws {
        let ware = try XCTUnwrap(BottleGlassware.shipped)
        func check(_ rect: [Int], in name: String, times: Int = 1, _ what: String) throws {
            let pixels = try XCTUnwrap(ware.sheet(of: name)).pixels
            XCTAssertEqual(rect.count, 4, what)
            XCTAssertGreaterThanOrEqual(min(rect[0], rect[1]), 0, what)
            XCTAssertLessThanOrEqual(rect[0] + rect[2], pixels.width, what)
            XCTAssertLessThanOrEqual(rect[1] + rect[3] * times, pixels.height, what)
        }
        for (name, model) in ware.bottles {
            for (layer, rect) in model.tiles { try check(rect, in: name, "\(name) \(layer)") }
        }
        // Painted black, painted white, then how much each covers.
        for (name, closure) in ware.closures { try check(closure.rect, in: "closures", times: 3, name) }
    }

    func testWhatClosesABottleLeavesItsNeck() throws {
        let ware = try XCTUnwrap(BottleGlassware.shipped)
        for silhouette in Traits.Silhouette.allCases {
            for closure in [Traits.Closure.stopper, .cage, .wood, .swing] {
                // As short and as wide a neck as a scan may read.
                for isExtreme in [false, true] {
                    let style = scan(.spirit) {
                        $0.bottleShape = silhouette
                        $0.closure = closure
                        guard isExtreme else { return }
                        ($0.bodyWidth, $0.neckWidth, $0.shoulderStart, $0.shoulderEnd) = (76, 24, 10, 22)
                    }
                    let shot = BottleArtwork.shot(style: style, text: text, legible: false, density: 0.4)
                    guard case .bottle(let bottle) = shot.subject else { return XCTFail(silhouette.rawValue) }
                    let place = bottle.place
                    let (mouth, _) = BottlePhotograph.seat(of: bottle.closure, on: place, neck: ware.closureNeck)
                    XCTAssertGreaterThan((place.shoulderStart - mouth) / (place.shoulderStart - place.top), 0.3, "\(silhouette) \(closure)")
                    XCTAssertNotNil(shot.develop(), "\(silhouette) \(closure)")
                }
            }
        }
    }

    func testEveryFamilyHasItsPictureOnAHomeCardToo() {
        for family in BottleArtwork.LabelFamily.allCases {
            for look in 0..<9 {
                let style = BottleArtwork.Style.of(id: "\(look)", beverageType: .wine, subtype: nil, color: .red, family: family, vintage: 2019)
                XCTAssertNotNil(picture(style), "\(family) \(look)")
                XCTAssertNotNil(picture(style, legible: true), "\(family) \(look)")
            }
        }
    }

    func testEveryDrinkHasItsPicture() {
        for type in [BeverageType.beer, .spirit, .cider, .sake, .other] {
            for subtype in [nil] + BeverageSubtype.allowed(for: type).map(Optional.some) {
                let style = BottleArtwork.Style.of(id: "drink", beverageType: type, subtype: subtype, color: nil)
                XCTAssertNotNil(style.template, "\(type) \(String(describing: subtype))")
                XCTAssertNotNil(picture(style), "\(type) \(String(describing: subtype))")
            }
        }
    }

    func testEveryScannedBottleHasItsPicture() {
        for silhouette in Traits.Silhouette.allCases {
            XCTAssertNotNil(picture(scan { $0.bottleShape = silhouette }), silhouette.rawValue)
        }
        for closure in [Traits.Closure.capsule, .wax, .foil, .screw, .wood, .crown, .cage, .cork, .swing, .stopper] {
            XCTAssertNotNil(picture(scan { $0.closure = closure }), closure.rawValue)
        }
    }

    func testAPictureIsDrawnAtTheSizeAskedForAndLeavesTheAirAroundTheBottleClear() throws {
        let image = try XCTUnwrap(picture(scan { $0.bottleShape = .bordeaux }))
        XCTAssertEqual(image.height, 150)
        let pixels = try XCTUnwrap(BottlePixels(image)).channel(3, x: 0, y: 0, width: image.width, height: image.height)
        XCTAssertEqual(pixels.values[0], 0, accuracy: 0.01)
        XCTAssertGreaterThan(pixels.values[75 * image.width + image.width / 2], 0.95)
    }

    // MARK: What the scan reads off the label

    func testTheBandTheCutAndTheSlantGoBackToTheServerAsTheyWereRead() {
        let input = traits {
            $0.cut = .crenellated
            $0.bandColor = 0x1B2440
            $0.bandPlace = .bottom
            $0.titleSlant = -12
            $0.titleMetallic = true
        }.graphQLInput
        XCTAssertEqual(input.cut.unwrapped?.rawValue, "CRENELLATED")
        XCTAssertEqual(input.bandColor.unwrapped, "#1b2440")
        XCTAssertEqual(input.bandPlace.unwrapped?.rawValue, "BOTTOM")
        XCTAssertEqual(input.titleSlant.unwrapped, -12)
        XCTAssertEqual(input.titleMetallic.unwrapped, true)
    }

    func testALabelScannedBeforeTheyWereReadSendsNoneOfThem() {
        let input = traits().graphQLInput
        XCTAssertNil(input.cut.unwrapped)
        XCTAssertNil(input.bandColor.unwrapped)
        XCTAssertNil(input.bandPlace.unwrapped)
        XCTAssertNil(input.titleSlant.unwrapped)
        XCTAssertNil(input.titleMetallic.unwrapped)
    }

    func testEveryCutAndEveryBandHasItsPicture() {
        for cut in Traits.Cut.allCases {
            for place in Traits.BandPlace.allCases {
                let style = scan {
                    $0.cut = cut
                    $0.frame = true
                    $0.band = true
                    $0.bandColor = 0x1B2440
                    $0.bandPlace = place
                    $0.titleSlant = 14
                    $0.titleMetallic = true
                }
                XCTAssertNotNil(picture(style), "\(cut) \(place)")
            }
        }
    }
}
