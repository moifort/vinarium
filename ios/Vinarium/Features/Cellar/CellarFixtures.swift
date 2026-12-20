import Foundation

extension CellarSummary {
    /// Two small cellars and a large reserve, as the cave mockups show them.
    static let previews: [CellarSummary] = [
        CellarSummary(id: "bas", name: "Cave du bas", isPrimary: true, rows: 5, cols: 6),
        CellarSummary(id: "garage", name: "Garage", isPrimary: false, rows: 3, cols: 6),
        CellarSummary(id: "reserve", name: "Grande réserve", isPrimary: false, rows: 26, cols: 100),
    ]
}

extension CellarCuvee {
    /// Wines spread over the preview cellars.
    static let previews: [CellarCuvee] = [
        make("pavillon", "Pavillon Rouge", producer: "Château Margaux", vintage: 2015, color: .red, family: .chateau, slots: [
            ("bas", 0, 0), ("bas", 0, 4), ("garage", 0, 5),
            ("reserve", 2, 7), ("reserve", 2, 8), ("reserve", 2, 9),
            ("reserve", 12, 62), ("reserve", 12, 63), ("reserve", 23, 91),
        ]),
        make("charmes", "Les Charmes", producer: "Domaine Roulot", vintage: 2020, color: .white, family: .burgundy, slots: [
            ("bas", 0, 1), ("bas", 2, 2),
        ]),
        make("bandol", "Bandol Rosé", producer: "Domaine Tempier", vintage: 2023, color: .rosé, family: .provence, slots: [
            ("bas", 1, 0), ("reserve", 5, 10), ("reserve", 5, 11), ("reserve", 17, 87),
        ]),
        make("blanc", "Blanc de Blancs", producer: "Pierre Péters", vintage: 2017, color: .white, family: .champagne, slots: [
            ("reserve", 3, 83), ("reserve", 20, 2),
        ]),
    ]

    private static func make(
        _ key: String, _ name: String, producer: String, vintage: Int, color: WineColor,
        family: BottleArtwork.LabelFamily?, slots: [(String, Int, Int)]
    ) -> CellarCuvee {
        CellarCuvee(
            key: key,
            wine: Wine(
                id: "\(key)-1", name: name, color: color, domain: producer, vintage: vintage,
                isInCellar: true, labelFamily: family, createdAt: .now, updatedAt: .now
            ),
            slots: slots.enumerated().map { index, slot in
                CuveeSlot(
                    beverageId: "\(key)-\(index + 1)", cellarId: slot.0, row: slot.1, col: slot.2,
                    rowLabel: String(UnicodeScalar(UInt8(65 + slot.1))), colLabel: slot.2 + 1
                )
            }
        )
    }
}
