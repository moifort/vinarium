import Foundation

/// How long ago a bottle moved, as Home groups its recent activity. Weeks are the
/// calendar's: on a Monday, last Thursday belongs to last week.
enum MovementPeriod: Hashable {
    case today
    case yesterday
    case thisWeek
    case lastWeek
    case weeks(Int)
    case months(Int)
    case years(Int)

    init(of date: Date, now: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
        let day = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        guard days > 1 else {
            self = days == 1 ? .yesterday : .today
            return
        }
        let weekStart = { (day: Date) in calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day }
        let weeks = calendar.dateComponents([.weekOfYear], from: weekStart(day), to: weekStart(today)).weekOfYear ?? days / 7
        switch weeks {
        case ...0: self = .thisWeek
        case 1: self = .lastWeek
        case 2...3: self = .weeks(weeks)
        default:
            let months = max(1, calendar.dateComponents([.month], from: day, to: today).month ?? 1)
            self = months < 12 ? .months(months) : .years(months / 12)
        }
    }

    var title: String {
        switch self {
        case .today: String(localized: "Aujourd’hui")
        case .yesterday: String(localized: "Hier")
        case .thisWeek: String(localized: "Cette semaine")
        case .lastWeek: String(localized: "La semaine dernière")
        case let .weeks(count): String(localized: "Il y a \(count) semaines")
        case .months(1): String(localized: "Il y a un mois")
        case let .months(count): String(localized: "Il y a \(count) mois")
        case .years(1): String(localized: "Il y a un an")
        case let .years(count): String(localized: "Il y a \(count) ans")
        }
    }
}
