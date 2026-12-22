import Foundation

extension CellarSummary {
    /// Small, wide and large cellars, as the cave mockups show them.
    static let previews: [CellarSummary] = [
        CellarSummary(id: "bas", name: "Cave du bas", isPrimary: true, rows: 5, cols: 6),
        CellarSummary(id: "garage", name: "Garage", isPrimary: false, rows: 3, cols: 6),
        CellarSummary(id: "large", name: "Cave large", isPrimary: false, rows: 6, cols: 16),
        CellarSummary(id: "reserve", name: "Grande réserve", isPrimary: false, rows: 26, cols: 100),
    ]
}

extension CellarCuvee {
    /// Wines spread over the preview cellars.
    static let previews: [CellarCuvee] = [
        make("pavillon", "Pavillon Rouge", producer: "Château Margaux", vintage: 2015, color: .red, family: .chateau, favorite: true, slots: [
            ("bas", 0, 0), ("bas", 0, 4), ("bas", 1, 1), ("garage", 0, 5),
            ("large", 0, 0), ("large", 0, 1), ("large", 0, 2),
            ("reserve", 2, 7), ("reserve", 2, 8), ("reserve", 2, 9),
            ("reserve", 12, 62), ("reserve", 12, 63), ("reserve", 23, 91),
        ]),
        make("charmes", "Les Charmes", producer: "Domaine Roulot", vintage: 2020, color: .white, family: .burgundy, slots: [
            ("bas", 0, 1), ("bas", 2, 2), ("garage", 1, 2),
            ("large", 0, 3), ("large", 1, 13),
            ("reserve", 5, 30), ("reserve", 5, 31),
        ]),
        make("bandol", "Bandol Rosé", producer: "Domaine Tempier", vintage: 2023, color: .rosé, family: .provence, slots: [
            ("bas", 1, 0), ("large", 1, 0),
            ("reserve", 5, 10), ("reserve", 5, 11), ("reserve", 17, 87),
        ]),
        make("blanc", "Blanc de Blancs", producer: "Pierre Péters", vintage: 2017, color: .white, family: .champagne, slots: [
            ("bas", 0, 3), ("bas", 3, 5), ("large", 0, 5),
            ("reserve", 3, 83), ("reserve", 20, 2),
        ]),
        make("latour", "Château Latour", producer: "Pauillac", vintage: 2016, color: .red, family: .chateau, slots: [
            ("bas", 0, 5), ("bas", 1, 5), ("large", 0, 7), ("large", 0, 8),
            ("reserve", 2, 13),
        ]),
        make("tache", "La Tâche", producer: "Domaine de la Romanée-Conti", vintage: 2018, color: .red, family: .burgundy, favorite: true, slots: [
            ("bas", 1, 2), ("bas", 2, 5), ("large", 0, 12), ("large", 1, 1), ("large", 1, 2),
        ]),
        make("hune", "Clos Sainte Hune", producer: "Trimbach", vintage: 2019, color: .white, family: .alsace, slots: [
            ("bas", 1, 3), ("bas", 2, 1), ("large", 0, 14), ("large", 2, 1),
        ]),
        make("canon", "Château Canon", producer: "Saint-Émilion", vintage: 2018, color: .red, family: .chateau, slots: [
            ("bas", 2, 4), ("bas", 3, 4), ("garage", 0, 0), ("large", 0, 10), ("large", 2, 3), ("large", 2, 4),
        ]),
        make("krug", "Grande Cuvée", producer: "Krug", vintage: 2014, color: .white, family: .champagne, slots: [
            ("bas", 3, 0), ("garage", 0, 1), ("large", 1, 6),
        ]),
    ]

    private static func make(
        _ key: String, _ name: String, producer: String, vintage: Int, color: WineColor,
        family: BottleArtwork.LabelFamily?, favorite: Bool = false,
        slots: [(String, Int, Int)]
    ) -> CellarCuvee {
        CellarCuvee(
            key: key,
            wine: Wine(
                id: "\(key)-1", name: name, color: color, domain: producer, vintage: vintage,
                drinkFrom: vintage + 5, drinkUntil: vintage + 15,
                isFavorite: favorite,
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

extension SlotChoice {
    /// The slots of the first preview cellar, with their bottles.
    static let previews: [SlotChoice] = {
        let cellar = CellarSummary.previews[0]
        let filled = CellarCuvee.previews.flatMap { cuvee in
            cuvee.slots.filter { $0.cellarId == cellar.id }.map { slot in
                CellarBottle(
                    wineId: slot.beverageId, cellarId: cellar.id, wine: cuvee.wine,
                    rowLabel: slot.rowLabel, colLabel: slot.colLabel, createdAt: .now
                )
            }
        }
        return all(in: CellarGrid(
            cellars: [cellar], bottles: filled, rows: cellar.rows, cols: cellar.cols, suggestion: nil
        ))
    }()
}
