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
        #expect(result.figures == .init(drinks: 2, tastings: 3, countries: 1, favorites: 1))
        #expect(result.ratings == [.init(stars: 5, count: 1)])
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
        #expect(showcase(tasted: tasted).kinds == [.red, .white, .sparkling, .sweet, .beer, .other])
    }

    @Test func placesAreFrenchRegionsAndTheCountriesDrunkEnough() {
        func from(_ country: String?, _ region: String?) -> (inout Wine) -> Void {
            { $0.country = country; $0.region = region }
        }
        let tasted = some(2, "rhone", from("France", "Rhône")) + some(1, "rhone-", from("France", "rhone"))
            + some(1, "bordeaux", from(nil, "Bordeaux")) + some(5, "it", from("Italie", "Toscane"))
            + some(4, "es", from("Espagne", "Rioja")) + some(1, "nowhere", from(nil, nil))
        let cards = showcase(tasted: tasted).sections.first?.cards ?? []
        #expect(cards.count == 4)
        guard cards.count == 4, case let .country(_, italian) = cards[0], case let .abroad(spanish) = cards[3] else {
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
            .init(drink: .beer, cards: [.style(.beer, .ipa), .style(.beer, .other)]),
            .init(drink: .spirit, cards: [.style(.spirit, .rum)]),
        ])
        #expect(showcase(tasted: Array(wines.prefix(1))).sections == [.init(drink: .wine, cards: [.region("Alsace")])])
    }

    @Test func giftsAreTheLastTwoReceived() {
        func received(_ id: String, _ date: Date) -> Wine { Wine(id: id, name: id, createdAt: date, updatedAt: date) }
        let gifted = [received("old", day(2024, 1, 1)), received("last", day(2026, 5, 1)), received("before", day(2025, 1, 1))]
        #expect(showcase(gifted: gifted).gifts.map(\.id) == ["last", "before"])
    }

    @Test func ratingsLeaveEmptyLevelsOut() {
        let tasted = [5, 3, 5, nil].enumerated().map { index, stars in wine("\(index)") { $0.rating = stars } }
        #expect(showcase(tasted: tasted).ratings == [.init(stars: 5, count: 2), .init(stars: 3, count: 1)])
    }

    @Test func everyCardHasItsLandscape() {
        for showcase in [WinesShowcase.preview, .previewStyles] {
            for card in showcase.sections.flatMap(\.cards) {
                #expect(card.landscape != nil, "\(card)")
            }
        }
        for kind in WinesShowcase.Kind.allCases {
            #expect(Bundle.main.url(forResource: "type-\(kind.rawValue).webp", withExtension: nil) != nil, "\(kind)")
        }
    }

    @Test func linkDropsFiltersAndKeepsAnAvailableSort() {
        var left = WineListFilters(sort: .price, sortDescending: false, colorFilter: .red)
        #expect(left.opened(on: .tasted) == WineListFilters(sort: .price, sortDescending: false, statusFilter: .consumed))
        left.sort = .person
        #expect(left.opened(on: .favorites) == WineListFilters(mode: .favorites))
    }
}
