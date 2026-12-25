import XCTest
@testable import Vinarium

final class LabelTitleTests: XCTestCase {
    private func titles(_ name: String, producer: String? = nil, appellation: String? = nil, classification: String? = nil) -> [String] {
        BottleArtwork.LabelText(
            producer: producer, name: name, vintage: nil,
            appellation: appellation, classification: classification, kind: nil
        ).titles
    }

    /// The scan of a Sauternes: the label showed "CHÂTEAU" over a line too small to read.
    func testANameHoldingTheWholeLabelComesDownToTheWine() {
        let full = "Château La Tour Blanche 1er Cru Classé en 1855 Sauternes"
        XCTAssertEqual(
            titles(full, producer: "Château La Tour Blanche", appellation: "Sauternes", classification: "1er Cru Classé en 1855"),
            [full, "Château La Tour Blanche Sauternes", "Château La Tour Blanche"]
        )
    }

    func testAMentionReadInPartOrSpeltAnotherWayIsFound() {
        let parts = titles("Château La Tour Blanche Sauternes 1er Cru Classé", appellation: "Sauternes", classification: "1er Cru Classé en 1855")
        XCTAssertEqual(parts.last, "Château La Tour Blanche")
        let spelt = titles("Château Batailley Premier Cru Classe en 1855", appellation: "Pauillac", classification: "1er Cru Classé")
        XCTAssertEqual(spelt.last, "Château Batailley")
    }

    func testAnAppellationThatIsTheWineOrItsProducerStays() {
        XCTAssertEqual(titles("Château Margaux", producer: "Château Margaux", appellation: "Margaux"), ["Château Margaux"])
        XCTAssertEqual(titles("Chambolle-Musigny Vieilles Vignes", appellation: "Chambolle-Musigny"), ["Chambolle-Musigny Vieilles Vignes"])
        XCTAssertEqual(titles("Sauternes", appellation: "Sauternes"), ["Sauternes"])
    }

    func testAnAppellationHoldingTheClassificationLeavesTheClimat() {
        XCTAssertEqual(
            titles("Chassagne-Montrachet 1er Cru Les Fairendes", appellation: "Chassagne-Montrachet 1er Cru", classification: "1er Cru").last,
            "Les Fairendes"
        )
    }

    /// A slanted title sets the estate over the name: "Château", then "La Tour Blanche".
    func testAnEstateIsSetApartFromItsName() {
        let tour = BottleArtwork.LabelText.estate(of: "Château La Tour Blanche")
        XCTAssertEqual(tour?.kind, "Château")
        XCTAssertEqual(tour?.name, "La Tour Blanche")
        XCTAssertEqual(BottleArtwork.LabelText.estate(of: "DOMAINE Tempier")?.name, "Tempier")
    }

    func testANameThatIsNotAnEstateStaysWhole() {
        for name in ["Clos Sainte Hune", "Mas Jullien", "Petrus", "Château", "Château Blanc"] {
            XCTAssertNil(BottleArtwork.LabelText.estate(of: name), name)
        }
    }
}
