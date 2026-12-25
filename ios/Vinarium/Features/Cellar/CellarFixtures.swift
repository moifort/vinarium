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

extension CellarSummary {
    /// A cellar without slots: the cupboard that keeps the spirits.
    static let cupboard = CellarSummary(
        id: "placard", name: "Placard", isPrimary: false, isOpen: true, rows: 1, cols: 1, placedCount: 12
    )
    /// A grid and the cupboard, as a household with both has them.
    static let withCupboard: [CellarSummary] = [
        CellarSummary(id: "bas", name: nil, isPrimary: true, rows: 6, cols: 6, capacity: 36, placedCount: 18),
        cupboard,
    ]
}

extension CellarCuvee {
    /// What the cupboard holds: spirits of several kinds, some in several bottles.
    static let cupboard: [CellarCuvee] = [
        spirit("lagavulin", "Lagavulin 16 ans", producer: "Lagavulin", .whisky, from: 1, bottles: 1, price: 89),
        spirit("nikka", "Nikka From The Barrel", producer: "Nikka", .whisky, from: 2, bottles: 2, price: 45),
        spirit("ardbeg", "Ardbeg 10 ans", producer: "Ardbeg", .whisky, from: 4, bottles: 1, price: 52),
        spirit("diplomatico", "Reserva Exclusiva", producer: "Diplomático", .rum, from: 5, bottles: 1, price: 42),
        spirit("trois-rivieres", "Cuvée de l’Océan", producer: "Trois Rivières", .rum, from: 6, bottles: 3),
        spirit("citadelle", "Citadelle", producer: "Maison Ferrand", .gin, from: 9, bottles: 1, price: 28),
        spirit("monkey", "Monkey 47", producer: "Black Forest Distillers", .gin, from: 10, bottles: 2, price: 39.9),
        spirit("prune", "Vieille Prune", producer: "Louis Roque", nil, from: 12, bottles: 1),
    ]

    /// A cupboard of wines of every colour, filled after two spirits: the wines still come first.
    static let wineCupboard: [CellarCuvee] = [
        spirit("lagavulin", "Lagavulin 16 ans", producer: "Lagavulin", .whisky, from: 1, bottles: 1),
        spirit("citadelle", "Citadelle", producer: "Maison Ferrand", .gin, from: 2, bottles: 1),
        cupboardWine("bandol", "Bandol Rosé", producer: "Domaine Tempier", 2023, .rosé, .provence, from: 3),
        cupboardWine("charmes", "Les Charmes", producer: "Domaine Roulot", 2020, .white, .burgundy, from: 4, bottles: 2),
        cupboardWine("billecart", "Brut Rosé", producer: "Billecart-Salmon", nil, .rosé, .champagne, sparkling: true, from: 6),
        cupboardWine("latour", "Château Latour", producer: "Pauillac", 2016, .red, .chateau, from: 7, bottles: 2),
        cupboardWine("blanc", "Blanc de Blancs", producer: "Pierre Péters", 2017, .white, .champagne, sparkling: true, from: 9),
        cupboardWine("tache", "La Tâche", producer: "Domaine de la Romanée-Conti", 2018, .red, .burgundy, from: 10),
        cupboardWine("hune", "Clos Sainte Hune", producer: "Trimbach", 2019, .white, .alsace, from: 11),
        cupboardWine("canon", "Château Canon", producer: "Saint-Émilion", 2018, .red, .chateau, from: 12),
    ]

    private static func cupboardWine(
        _ key: String, _ name: String, producer: String, _ vintage: Int?, _ color: WineColor,
        _ family: BottleArtwork.LabelFamily, sparkling: Bool = false, from rank: Int, bottles: Int = 1
    ) -> CellarCuvee {
        CellarCuvee(
            key: key,
            wine: Wine(
                id: "\(key)-1", name: name, color: color, subtype: sparkling ? .sparkling : nil, domain: producer,
                vintage: vintage, isInCellar: true, labelFamily: family, createdAt: .now, updatedAt: .now
            ),
            slots: cupboardSlots(key, from: rank, bottles: bottles)
        )
    }

    private static func cupboardSlots(_ key: String, from rank: Int, bottles: Int, price: Double? = nil) -> [CuveeSlot] {
        (0..<bottles).map { index in
            CuveeSlot(
                beverageId: "\(key)-\(index + 1)", cellarId: "placard", row: 0, col: rank + index,
                rowLabel: "A", colLabel: rank + index + 1, hasSlot: false, price: price
            )
        }
    }

    private static func spirit(
        _ key: String, _ name: String, producer: String, _ subtype: BeverageSubtype?, from rank: Int, bottles: Int, price: Double? = nil
    ) -> CellarCuvee {
        CellarCuvee(
            key: key,
            wine: Wine(
                id: "\(key)-1", name: name, beverageType: .spirit, color: nil, subtype: subtype, domain: producer,
                purchasePrice: price, isInCellar: true, createdAt: .now, updatedAt: .now
            ),
            slots: cupboardSlots(key, from: rank, bottles: bottles, price: price)
        )
    }

    /// Wines spread over the preview cellars.
    static let previews: [CellarCuvee] = [
        make("pavillon", "Pavillon Rouge", producer: "Château Margaux", vintage: 2015, color: .red, family: .chateau, favorite: true, price: 250, prices: [2: 310], slots: [
            ("bas", 0, 0), ("bas", 0, 4), ("bas", 1, 1), ("garage", 0, 5),
            ("large", 0, 0), ("large", 0, 1), ("large", 0, 2),
            ("reserve", 2, 7), ("reserve", 2, 8), ("reserve", 2, 9),
            ("reserve", 12, 62), ("reserve", 12, 63), ("reserve", 23, 91),
        ]),
        make("charmes", "Les Charmes", producer: "Domaine Roulot", vintage: 2020, color: .white, family: .burgundy, price: 1250, slots: [
            ("bas", 0, 1), ("bas", 2, 2), ("garage", 1, 2),
            ("large", 0, 3), ("large", 1, 13),
            ("reserve", 5, 30), ("reserve", 5, 31),
        ]),
        make("bandol", "Bandol Rosé", producer: "Domaine Tempier", vintage: 2023, color: .rosé, family: .provence, price: 32.5, slots: [
            ("bas", 1, 0), ("large", 1, 0),
            ("reserve", 5, 10), ("reserve", 5, 11), ("reserve", 17, 87),
        ]),
        make("blanc", "Blanc de Blancs", producer: "Pierre Péters", vintage: 2017, color: .white, family: .champagne, price: 68, slots: [
            ("bas", 0, 3), ("bas", 3, 5), ("large", 0, 5),
            ("reserve", 3, 83), ("reserve", 20, 2),
        ]),
        make("latour", "Château Latour", producer: "Pauillac", vintage: 2016, color: .red, family: .chateau, price: 640, slots: [
            ("bas", 0, 5), ("bas", 1, 5), ("large", 0, 7), ("large", 0, 8),
            ("reserve", 2, 13),
        ]),
        make("tache", "La Tâche", producer: "Domaine de la Romanée-Conti", vintage: 2018, color: .red, family: .burgundy, favorite: true, slots: [
            ("bas", 1, 2), ("bas", 2, 5), ("large", 0, 12), ("large", 1, 1), ("large", 1, 2),
        ]),
        make("hune", "Clos Sainte Hune", producer: "Trimbach", vintage: 2019, color: .white, family: .alsace, price: 240, slots: [
            ("bas", 1, 3), ("bas", 2, 1), ("large", 0, 14), ("large", 2, 1),
        ]),
        make("canon", "Château Canon", producer: "Saint-Émilion", vintage: 2018, color: .red, family: .chateau, slots: [
            ("bas", 2, 4), ("bas", 3, 4), ("garage", 0, 0), ("large", 0, 10), ("large", 2, 3), ("large", 2, 4),
        ]),
        make("krug", "Grande Cuvée", producer: "Krug", vintage: 2014, color: .white, family: .champagne, price: 210, slots: [
            ("bas", 3, 0), ("garage", 0, 1), ("large", 1, 6),
        ]),
    ]

    /// The first preview cellar with two wine cases beside its slots, one of a wine that
    /// also has bottles in slots.
    static let withCases: [CellarCuvee] = previews.compactMap { cuvee in
        var slots = cuvee.slots.filter { $0.cellarId == "bas" }
        slots += (0 ..< (["pavillon": 6, "bandol": 11][cuvee.key] ?? 0)).map {
            CuveeSlot(
                beverageId: "\(cuvee.key)-case-\($0)", cellarId: "bas", row: 0, col: 0,
                rowLabel: "A", colLabel: 1, hasSlot: false, price: cuvee.wine.purchasePrice
            )
        }
        return slots.isEmpty ? nil : CellarCuvee(key: cuvee.key, wine: cuvee.wine, slots: slots)
    }

    private static func make(
        _ key: String, _ name: String, producer: String, vintage: Int, color: WineColor,
        family: BottleArtwork.LabelFamily?, favorite: Bool = false,
        price: Double? = nil, prices: [Int: Double] = [:], slots: [(String, Int, Int)]
    ) -> CellarCuvee {
        CellarCuvee(
            key: key,
            wine: Wine(
                id: "\(key)-1", name: name, color: color, domain: producer, vintage: vintage,
                purchasePrice: price, drinkFrom: vintage + 5, drinkUntil: vintage + 15,
                isFavorite: favorite,
                isInCellar: true, labelFamily: family, createdAt: .now, updatedAt: .now
            ),
            slots: slots.enumerated().map { index, slot in
                CuveeSlot(
                    beverageId: "\(key)-\(index + 1)", cellarId: slot.0, row: slot.1, col: slot.2,
                    rowLabel: String(UnicodeScalar(UInt8(65 + slot.1))), colLabel: slot.2 + 1,
                    price: prices[index] ?? price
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

#if DEBUG
extension HistoryPage {
    static let sampleCellars = [CellarSummary.previews[0], CellarSummary.cupboard]

    /// The sample as the server answers it for one cellar.
    static func sample(cellarID: String?) -> HistoryPage {
        guard let cellarID else { return sample }
        return HistoryPage(events: sample.events.filter { $0.cellarID == cellarID }, hasMore: false, endCursor: nil)
    }

    static var sample: HistoryPage {
        let calendar = Calendar.current
        func move(
            _ id: String, _ name: String, _ vintage: Int?, _ color: WineColor?, _ place: BottlePlace,
            _ day: Int, _ hour: Int, out: Bool = false, member: String? = nil, producer: String? = nil
        ) -> JournalMovement {
            let start = calendar.startOfDay(for: .now)
            let date = calendar.date(byAdding: DateComponents(day: -day, hour: hour), to: start) ?? start
            let cellar = if case .slot = place { sampleCellars[0] } else { sampleCellars[1] }
            return JournalMovement(
                wine: DashboardHistoryEvent(
                    type: out ? "out" : "in", date: date, wineId: id, wineName: name, wineBeverageType: .wine,
                    wineSubtype: nil, wineColor: color, wineVintage: vintage, place: place, rating: nil, memberName: member,
                    producer: producer
                ),
                actorID: member ?? "me", cellarID: cellar.id, cellarName: cellar.name
            )
        }
        return HistoryPage(
            events: [
                move("1", "Pavillon Rouge", 2015, .red, .slot("A5"), 0, 15, producer: "Château Margaux"),
                move("2", "Les Charmes", 2020, .white, .slot("C3"), 0, 13, out: true, member: "Camille"),
                move("3", "Les Charmes", 2020, .white, .slot("C4"), 0, 12, out: true, member: "Camille"),
                move("4", "Bandol Rosé", 2023, .rosé, .cellar("Placard"), 0, 10, producer: "Domaine Tempier"),
                move("5", "Château Canon", 2018, .red, .slot("A1"), 1, 21, out: true),
                move("6", "Blanc de Blancs", 2017, .white, .slot("A4"), 1, 19, member: "Léa"),
                move("7", "Clos Sainte Hune", 2019, .white, .slot("C2"), 1, 16, producer: "Trimbach"),
                move("8", "Châteauneuf-du-Pape Cuvée Réservée", 2015, .red, .cellar("Placard"), 3, 18, out: true),
                move("9", "Châteauneuf-du-Pape Cuvée Réservée", 2015, .red, .cellar("Placard"), 3, 17, out: true),
            ],
            hasMore: false, endCursor: nil
        )
    }
}
#endif
