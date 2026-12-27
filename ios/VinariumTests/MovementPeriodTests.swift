import XCTest
@testable import Vinarium

/// Home groups its recent activity by period, each written once.
@MainActor
final class MovementPeriodTests: XCTestCase {
    /// Weeks start on Monday, as in France.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "fr_FR")
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func period(_ date: Date, on now: Date) -> MovementPeriod {
        MovementPeriod(of: date, now: now, calendar: calendar)
    }

    func testTheLastTwoDaysStandApartWhateverTheHour() {
        let thursday = day(2026, 12, 24, 0)
        XCTAssertEqual(period(day(2026, 12, 24, 23), on: thursday), .today)
        XCTAssertEqual(period(day(2026, 12, 25), on: thursday), .today, "a clock ahead is not the future")
        XCTAssertEqual(period(day(2026, 12, 23, 23), on: thursday), .yesterday)
        XCTAssertEqual(period(day(2026, 12, 20), on: day(2026, 12, 21)), .yesterday, "even across two weeks")
    }

    func testWeeksAreTheCalendarsNotSevenDays() {
        let thursday = day(2026, 12, 24)
        XCTAssertEqual(period(day(2026, 12, 21), on: thursday), .thisWeek)
        XCTAssertEqual(period(day(2026, 12, 20, 23), on: thursday), .lastWeek)
        XCTAssertEqual(period(day(2026, 12, 14, 0), on: thursday), .lastWeek)
        XCTAssertEqual(period(day(2026, 12, 13), on: thursday), .weeks(2))
        XCTAssertEqual(period(day(2026, 11, 30), on: thursday), .weeks(3))
        XCTAssertEqual(period(day(2026, 12, 17), on: day(2026, 12, 21)), .lastWeek, "last Thursday, on a Monday")
    }

    func testWeeksRunAcrossTheNewYear() {
        XCTAssertEqual(period(day(2026, 12, 29), on: day(2027, 1, 1)), .thisWeek)
        XCTAssertEqual(period(day(2026, 12, 22), on: day(2027, 1, 1)), .lastWeek)
    }

    func testOlderMovesCountMonthsThenYears() {
        let thursday = day(2026, 12, 24)
        XCTAssertEqual(period(day(2026, 11, 29), on: thursday), .months(1), "four weeks, not yet a full month")
        XCTAssertEqual(period(day(2026, 10, 25), on: thursday), .months(1))
        XCTAssertEqual(period(day(2026, 10, 24), on: thursday), .months(2))
        XCTAssertEqual(period(day(2025, 12, 25), on: thursday), .months(11))
        XCTAssertEqual(period(day(2025, 12, 24), on: thursday), .years(1))
        XCTAssertEqual(period(day(2023, 12, 24), on: thursday), .years(3))
    }

    func testOnlyTheFirstMoveOfAPeriodOpensIt() {
        let now = day(2026, 12, 24)
        let dates = [now, day(2026, 12, 24, 8), day(2026, 12, 23), day(2026, 12, 15), day(2026, 12, 14), nil]
        let items = dates.enumerated().map { index, date in
            HomeWineList.Item(
                id: "\(index)", wineId: "a", color: .red, producer: nil, name: "Les Charmes", vintage: 2020, date: date
            )
        }
        XCTAssertEqual(
            HomeCellarActivity.openings(items, now: now, calendar: calendar),
            ["0": .today, "2": .yesterday, "3": .lastWeek]
        )
        XCTAssertEqual(HomeCellarActivity.openings([]), [:])
    }
}
