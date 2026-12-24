import CoreGraphics
import Foundation

extension ScanResult {
    /// A label read on a shelf: the fields a checklist row shows.
    static func shelfLabel(
        name: String,
        domain: String?,
        vintage: Int?,
        appellation: String?,
        color: WineColor?,
        recognized: Bool = true,
        type: BeverageType = .wine,
        subtype: BeverageSubtype? = nil,
        region: String? = nil,
        country: String? = "France"
    ) -> ScanResult {
        ScanResult(
            recognized: recognized,
            name: name,
            beverageType: type,
            domain: domain,
            vintage: vintage,
            appellation: appellation,
            cuvee: nil,
            region: region,
            country: country,
            color: color,
            subtype: subtype,
            grapeVarieties: [],
            alcoholContent: nil,
            classification: nil,
            drinkFrom: nil,
            drinkUntil: nil,
            estimatedPrice: nil
        )
    }
}

extension ScanResult {
    /// The same wine, read on a case.
    func cased(_ size: Int?) -> ScanResult {
        var label = self
        label.isCase = true
        label.caseSize = size
        return label
    }
}

extension DetectedWine {
    /// A shelf of five wines, one of them already in the cellar and one unreadable.
    static let shelf: [DetectedWine] = [
        DetectedWine(
            id: 0,
            label: .shelfLabel(
                name: "Les Pierrelles", domain: "Domaine Belle", vintage: 2020,
                appellation: "Crozes-Hermitage", color: .red
            ),
            count: 3,
            boxes: [
                CGRect(x: 0.02, y: 0.1, width: 0.12, height: 0.8),
                CGRect(x: 0.15, y: 0.1, width: 0.12, height: 0.8),
                CGRect(x: 0.28, y: 0.1, width: 0.12, height: 0.8),
            ],
            inCellar: 2
        ),
        DetectedWine(
            id: 1,
            label: .shelfLabel(
                name: "Clos des Mouches", domain: "Joseph Drouhin", vintage: 2019,
                appellation: "Beaune Premier Cru", color: .white
            ),
            count: 2,
            boxes: [
                CGRect(x: 0.42, y: 0.1, width: 0.12, height: 0.8),
                CGRect(x: 0.55, y: 0.1, width: 0.12, height: 0.8),
            ],
            inCellar: 0
        ),
        DetectedWine(
            id: 2,
            label: .shelfLabel(
                name: "Whispering Angel", domain: "Château d'Esclans", vintage: 2023,
                appellation: "Côtes de Provence", color: .rosé
            ),
            count: 1,
            boxes: [CGRect(x: 0.68, y: 0.1, width: 0.1, height: 0.8)],
            inCellar: 0
        ),
        DetectedWine(
            id: 3,
            label: .shelfLabel(
                name: "Brut Réserve", domain: "Billecart-Salmon", vintage: nil,
                appellation: "Champagne", color: .white
            ),
            count: 1,
            boxes: [CGRect(x: 0.79, y: 0.1, width: 0.09, height: 0.8)],
            inCellar: 0
        ),
        DetectedWine(
            id: 4,
            label: .shelfLabel(
                name: "", domain: nil, vintage: nil, appellation: nil, color: nil,
                recognized: false
            ),
            count: 1,
            boxes: [CGRect(x: 0.89, y: 0.1, width: 0.09, height: 0.8)],
            inCellar: 0
        ),
    ]
    /// A shelf of every kind of drink but one: a wine, a whisky, a beer, a cider, a sake.
    static let mixed: [DetectedWine] = [
        line(0, .shelfLabel(
            name: "Les Pierrelles", domain: "Domaine Belle", vintage: 2020, appellation: "Crozes-Hermitage", color: .red
        ), count: 3, inCellar: 2),
        line(1, .shelfLabel(
            name: "46 French Oaked", domain: "Maker's Mark", vintage: nil, appellation: nil, color: nil,
            type: .spirit, subtype: .whisky, region: "Kentucky", country: "États-Unis"
        )),
        line(2, .shelfLabel(
            name: "La Chouffe", domain: "Brasserie d'Achouffe", vintage: nil, appellation: nil, color: nil,
            type: .beer, subtype: .blonde, country: "Belgique"
        )),
        line(3, .shelfLabel(
            name: "Sidre Original", domain: "Éric Bordelet", vintage: nil, appellation: nil, color: nil,
            type: .cider, region: "Normandie"
        )),
        line(4, .shelfLabel(
            name: "Dassai 45", domain: "Asahi Shuzo", vintage: nil, appellation: nil, color: nil,
            type: .sake, subtype: .daiginjo, country: "Japon"
        )),
    ]

    /// Names that take several lines, and a drink of the last kind.
    static let longNames: [DetectedWine] = [
        line(0, .shelfLabel(
            name: "Romanée-Saint-Vivant Grand Cru Marey-Monge", domain: "Domaine de la Romanée-Conti", vintage: 2017,
            appellation: "Romanée-Saint-Vivant", color: .red
        ), count: 57),
        line(1, .shelfLabel(
            name: "Single Barrel Kentucky Straight Bourbon Whisky Private Selection", domain: "Maker's Mark",
            vintage: nil, appellation: nil, color: nil, type: .spirit, subtype: .whisky, region: "Kentucky"
        ), count: 3),
        line(2, .shelfLabel(
            name: "Original", domain: "Maison Gimber", vintage: nil, appellation: nil, color: nil,
            type: .other, country: "Belgique"
        )),
    ]

    /// Three labels, none of them read.
    static let unreadable: [DetectedWine] = (0 ..< 3).map {
        line($0, .shelfLabel(
            name: "", domain: nil, vintage: nil, appellation: nil, color: nil, recognized: false, type: .other,
            country: nil
        ))
    }

    /// Loose bottles around a case of six, and a case that does not say what it holds.
    static let withCases: [DetectedWine] = [
        line(0, .shelfLabel(
            name: "Château Talbot", domain: nil, vintage: 2018, appellation: "Saint-Julien", color: .red
        ).cased(6), count: 6, cases: 1),
        line(1, .shelfLabel(
            name: "Clos des Mouches", domain: "Joseph Drouhin", vintage: 2019, appellation: "Beaune Premier Cru",
            color: .white
        ).cased(nil), count: 1, cases: 1),
        line(2, .shelfLabel(
            name: "Les Pierrelles", domain: "Domaine Belle", vintage: 2020, appellation: "Crozes-Hermitage", color: .red
        ), count: 3, inCellar: 2),
        line(3, .shelfLabel(
            name: "Whispering Angel", domain: "Château d'Esclans", vintage: 2023, appellation: "Côtes de Provence",
            color: .rosé
        )),
    ]

    private static func line(
        _ id: Int, _ label: ScanResult, count: Int = 1, inCellar: Int = 0, cases: Int = 0
    ) -> DetectedWine {
        DetectedWine(id: id, label: label, count: count, boxes: [], inCellar: inCellar, cases: cases)
    }
}

extension BottleToPlace {
    static let preview = BottleToPlace(
        AddedBottle(id: "a", name: "Les Pierrelles", beverageType: .wine, color: .red, vintage: 2020),
        of: DetectedWine.mixed[0]
    )

    static let previewCase = preview(cases: 1)
    static let previewTwoCases = preview(cases: 2)

    private static func preview(cases: Int) -> BottleToPlace {
        var bottle = BottleToPlace(
            AddedBottle(id: "case", name: "Château Talbot", beverageType: .wine, color: .red, vintage: 2018),
            of: DetectedWine.withCases[0]
        )
        bottle.cases = cases
        return bottle
    }
}

extension CellarSlots {
    static let preview = CellarSlots(
        cellars: CellarSummary.withCupboard, isOpen: false, rows: 4, columns: 6,
        occupied: ["A1", "A4", "A5", "B2", "B3", "B6", "C1", "C3", "C4", "D3", "D4", "D6"]
    )

    static let large = CellarSlots(
        cellars: CellarSummary.withCupboard, isOpen: false, rows: 12, columns: 20,
        occupied: Set((0 ..< 12).flatMap { row in
            stride(from: 1, through: 20, by: 3).map { "\(String(UnicodeScalar(UInt8(65 + row))))\($0)" }
        })
    )
}

extension BottlePlacementPage.Cellar {
    static let preview = Self.slots(of: .preview)
    static let previewLarge = Self.slots(of: .large)

    private static func slots(of plan: CellarSlots) -> Self {
        .slots(plan.slots, free: Set(plan.slots.joined()).subtracting(plan.occupied), selected: plan.firstFree)
    }
}

extension PlacedWine {
    /// Bottles in two cellars, one of them without slots, and one left outside.
    static let mixed: [PlacedWine] = [
        placed(0, ["A2", "A3", "A6"]), placed(1, [], open: 1), placed(2, ["B1"]), placed(3, ["B4"]), placed(4, []),
    ]

    static let outside: [PlacedWine] = DetectedWine.mixed.indices.map { placed($0, []) }

    /// A case beside the slots, two in a cellar without any, one half emptied and bottles.
    static let withCases: [PlacedWine] = [
        cased(0, cases: 1, slots: [], left: 6), cased(1, cases: 2, slots: [], left: 24, in: CellarSummary.cupboard),
        cased(0, cases: 1, slots: ["A2", "A3"], left: 4), placed(2, ["B1"]),
    ].enumerated().map { index, wine in
        PlacedWine(
            id: "\(index)", producer: wine.producer, look: wine.look, bottles: wine.bottles, cases: wine.cases,
            placements: wine.placements
        )
    }

    private static func cased(
        _ index: Int, cases: Int, slots: [String], left: Int, in cellar: CellarSummary = CellarSummary.withCupboard[0]
    ) -> PlacedWine {
        let wine = DetectedWine.withCases[index]
        return PlacedWine(
            id: "\(index)", producer: wine.producer, look: wine.look, bottles: slots.count + left, cases: cases,
            placements: slots.map {
                BottlePlacement(
                    spot: .slot(row: String($0.prefix(1)), column: Int($0.dropFirst()) ?? 1, cellarId: cellar.id),
                    place: .slot($0), cellarName: cellar.displayName
                )
            } + (0 ..< left).map { _ in
                BottlePlacement(
                    spot: .beside(cellarId: cellar.id), place: .cellar(cellar.displayName),
                    cellarName: cellar.displayName, inCase: true
                )
            }
        )
    }

    private static func placed(_ index: Int, _ slots: [String], open: Int = 0) -> PlacedWine {
        let wine = DetectedWine.mixed[index]
        let main = CellarSummary.withCupboard[0].displayName
        return PlacedWine(
            id: "\(index)", producer: wine.producer, look: wine.look, bottles: wine.count,
            placements: slots.map {
                BottlePlacement(
                    spot: .slot(row: String($0.prefix(1)), column: Int($0.dropFirst()) ?? 1, cellarId: "bas"),
                    place: .slot($0), cellarName: main
                )
            } + (0 ..< open).map { _ in
                BottlePlacement(spot: .open(cellarId: "placard"), place: .cellar("Placard"), cellarName: "Placard")
            }
        )
    }
}
