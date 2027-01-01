import Foundation
import Testing

@testable import Vinarium

struct WinesShowcaseTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func wine(_ id: String, _ edit: (inout Wine) -> Void = { _ in }) -> Wine {
        var wine = Wine(id: id, name: id, createdAt: .distantPast, updatedAt: .distantPast)
        edit(&wine)
        return wine
    }

    private func showcase(
        inCellar: [Wine] = [], tasted: [Wine] = [], favorites: [Wine] = [], gifted: [Wine] = [],
        recommended: [Wine] = [], today: Date? = nil
    ) -> WinesShowcase {
        WinesShowcase(
            inCellar: inCellar, tasted: tasted, favorites: favorites, gifted: gifted, recommended: recommended,
            today: today ?? day(2026, 12, 24), calendar: calendar
        )
    }

    private func some(_ count: Int, _ prefix: String, _ edit: @escaping (inout Wine) -> Void) -> [Wine] {
        (0..<count).map { wine("\(prefix)\($0)", edit) }
    }

    @Test func yearAgoKeepsTheWeekAroundTheDayClosestFirst() {
        let tasted = [
            wine("tooEarly") { $0.consumedDate = day(2025, 12, 16) },
            wine("first") { $0.consumedDate = day(2025, 12, 17, hour: 0) },
            wine("eve") { $0.consumedDate = day(2025, 12, 23, hour: 23) },
            wine("last") { $0.consumedDate = day(2025, 12, 31, hour: 23) },
            wine("tooLate") { $0.consumedDate = day(2026, 1, 1, hour: 0) },
            wine("today") { $0.consumedDate = day(2026, 12, 24) },
            wine("undated"),
        ]
        #expect(showcase(tasted: tasted).yearAgo.map(\.id) == ["eve", "last", "first"])
    }

    @Test func yearAgoFromALeapDay() {
        let tasted = [wine("a") { $0.consumedDate = day(2027, 2, 28) }]
        #expect(showcase(tasted: tasted, today: day(2028, 2, 29)).yearAgo.map(\.id) == ["a"])
    }

    @Test func theSameWineDrunkTwiceIsOneDrinkAndTwoTastings() {
        func bottle(_ id: String, _ edit: (inout Wine) -> Void = { _ in }) -> Wine {
            var wine = Wine(id: id, name: "Les Pierrelles", createdAt: .distantPast, updatedAt: .distantPast)
            wine.domain = "Domaine Belle"
            wine.vintage = 2020
            wine.country = "France"
            edit(&wine)
            return wine
        }
        let result = showcase(
            inCellar: [bottle("kept")],
            tasted: [bottle("a") { $0.rating = 5 }, bottle("b") { $0.rating = 5 }, bottle("other") { $0.vintage = 2021; $0.country = "Frankreich" }],
            favorites: [bottle("a"), bottle("b")],
            recommended: [wine("hearsay") { $0.country = "Italie" }]
        )
        #expect(result.figures == .init(drinks: 2, tastings: 3, countries: 1, favorites: 1, wishes: 1))
        #expect(result.best == .drink(.init(bottle("a") { $0.rating = 5 }), stars: 5))
        #expect(result.recommended.map(\.id) == ["hearsay"])
    }

    @Test func anEmptyAccountShowsNoShelf() {
        #expect(showcase() == WinesShowcase())
    }

    @Test func kindsCoverEveryDrinkMostNumerousFirst() {
        let tasted = [
            wine("red") { $0.color = .red }, wine("red2") { $0.color = .red },
            wine("jaune") { $0.color = .white; $0.subtype = .vinJaune },
            wine("champagne") { $0.color = .white; $0.subtype = .sparkling },
            wine("porto") { $0.color = .red; $0.subtype = .porto },
            wine("beer") { $0.beverageType = .beer }, wine("unknown"),
        ]
        #expect(showcase(tasted: tasted).kinds.map(\.kind) == [.red, .white, .sparkling, .sweet, .beer, .other])
    }

    @Test func placesAreFrenchRegionsAndTheCountriesDrunkEnough() {
        func from(_ country: String?, _ region: String?) -> (inout Wine) -> Void {
            { $0.country = country; $0.region = region }
        }
        let tasted = some(2, "rhone", from("France", "Rhône")) + some(1, "rhone-", from("France", "rhone"))
            + some(1, "bordeaux", from(nil, "Bordeaux")) + some(5, "it", from("Italie", "Toscane"))
            + some(4, "es", from("Espagne", "Rioja")) + some(1, "nowhere", from(nil, nil))
        let cards = showcase(tasted: tasted).sections.first?.places.map(\.card) ?? []
        #expect(cards.count == 4)
        guard cards.count == 4, case let .country(_, "IT", italian) = cards[0], case let .abroad(spanish) = cards[3] else {
            Issue.record("unexpected cards: \(cards)")
            return
        }
        #expect(italian == "it-toscana")
        #expect(cards[1...2] == [.region("Rhône"), .region("Bordeaux")])
        #expect(spanish == "es-rioja")
    }

    @Test func theMainDrinkLeadsAndTheOthersNeedTen() {
        let beers = some(12, "beer") { $0.beverageType = .beer; $0.subtype = .ipa } + [wine("odd") { $0.beverageType = .beer }]
        let spirits = some(10, "spirit") { $0.beverageType = .spirit; $0.subtype = .rum }
        let wines = some(9, "wine") { $0.country = "France"; $0.region = "Alsace" }
        let result = showcase(tasted: wines + spirits + beers)
        #expect(result.mainDrink == .beer)
        #expect(result.sections == [
            .init(drink: .beer, places: [.init(card: .style(.beer, .ipa), count: 12), .init(card: .style(.beer, .other), count: 1)]),
            .init(drink: .spirit, places: [.init(card: .style(.spirit, .rum), count: 10)]),
        ])
        #expect(showcase(tasted: Array(wines.prefix(1))).sections == [.init(drink: .wine, places: [.init(card: .region("Alsace"), count: 1)])])
    }

    @Test func giftsAreTheLastTwoReceived() {
        func received(_ id: String, _ date: Date) -> Wine { Wine(id: id, name: id, createdAt: date, updatedAt: date) }
        let gifted = [received("old", day(2024, 1, 1)), received("last", day(2026, 5, 1)), received("before", day(2025, 1, 1))]
        #expect(showcase(gifted: gifted).gifts.map(\.id) == ["last", "before"])
    }

    @Test func ratingsAndTheGoodPriceWaitForFiveRatedDrinks() {
        func rated(_ stars: [Int?]) -> [Wine] {
            stars.enumerated().map { index, stars in
                wine("\(index)") { $0.rating = stars; $0.purchasePrice = Double(10 * (index + 1)) }
            }
        }
        let four = showcase(tasted: rated([5, 4, 5, 3, nil]))
        #expect(four.ratings.isEmpty && four.goodPrice == nil && four.bargains.isEmpty)
        let five = showcase(tasted: rated([5, 4, 5, 3, 3]))
        #expect(five.ratings == [.init(stars: 5, count: 2), .init(stars: 4, count: 1), .init(stars: 3, count: 2)])
        // The three rated 4 or 5 cost 10, 20 and 30 euros.
        #expect(five.goodPrice == 20)
        #expect(five.bargains.map(\.id) == ["0", "1"])
    }

    @Test func aGoodPriceNeedsThreePrices() {
        let tasted = (0..<5).map { index in wine("\(index)") { $0.rating = 5; $0.purchasePrice = index < 2 ? 12 : nil } }
        let result = showcase(tasted: tasted)
        #expect(result.ratings.count == 1 && result.goodPrice == nil && result.bargains.isEmpty)
    }

    private func bourgogne(_ id: String, _ rating: Int?) -> Wine {
        wine(id) { $0.country = "France"; $0.region = "Bourgogne"; $0.rating = rating; $0.color = .red; $0.domain = "Domaine Roulot" }
    }

    @Test func aPlaceIsRankedFromThreeRatings() {
        let two = showcase(tasted: [bourgogne("a", 4), bourgogne("b", 5), bourgogne("c", nil)])
        #expect(two.best == .drink(.init(bourgogne("b", 5)), stars: 5))
        #expect(two.domains.isEmpty && two.kinds.first?.average == nil && two.sections.first?.places.first?.average == nil)

        let alsace = wine("z") { $0.country = "France"; $0.region = "Alsace"; $0.rating = 5 }
        let three = showcase(tasted: [bourgogne("a", 3), bourgogne("b", 5), bourgogne("c", 4), bourgogne("d", nil), alsace])
        #expect(three.best == .place(.init(card: .region("Bourgogne"), count: 4, average: 4), bottle: .init(bourgogne("b", 5))))
        #expect(three.domains.map(\.name) == ["Domaine Roulot"])
        #expect(three.domains.first?.count == 4 && three.domains.first?.average == 4)
        #expect(three.kinds.first { $0.kind == .red }?.average == 4)
    }

    @Test func nothingRatedHasNoBest() {
        #expect(showcase(tasted: [bourgogne("a", nil)]).best == nil)
    }

    @Test func aCardOpensExactlyWhatItCounts() {
        func from(_ country: String, _ region: String) -> (inout Wine) -> Void { { $0.country = country; $0.region = region } }
        let tasted = some(3, "rhone", from("France", "Rhône")) + some(1, "rhone-", from("France", "rhone"))
            + some(5, "it", from("Italie", "Toscane")) + some(2, "es", from("Espagne", "Rioja")) + some(1, "pt", from("Portugal", "Douro"))
            + some(11, "ipa") { $0.beverageType = .beer; $0.subtype = .ipa }
        let cellar = [wine("rhone0", from("France", "Rhône")), wine("new", from("France", "Rhône"))]
        let known = WinesShowcase.known(inCellar: cellar, tasted: tasted, favorites: [], gifted: [])
        let places = showcase(inCellar: cellar, tasted: tasted).sections.flatMap(\.places)
        #expect(places.count == 4)
        for place in places {
            #expect(WinesShowcase.wines(known, in: place.card).count == place.count, "\(place.card)")
        }
    }

    @Test func everyCardHasItsLandscape() {
        for showcase in [WinesShowcase.preview, .previewStyles] {
            for card in showcase.sections.flatMap(\.places).map(\.card) {
                #expect(card.landscape != nil, "\(card)")
            }
        }
        for kind in WinesShowcase.Kind.allCases {
            #expect(Bundle.main.url(forResource: "type-\(kind.rawValue).webp", withExtension: nil) != nil, "\(kind)")
        }
    }
}
