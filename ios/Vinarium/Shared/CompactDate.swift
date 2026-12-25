import Foundation

extension Date {
    /// A date without the full stop that closes an abbreviated month in some languages:
    /// "18 déc", "18 déc 2025". The one German writes after the day stays: "18. Dez".
    func compact(_ style: Date.FormatStyle) -> String {
        var text = formatted(style.attributedStyle)
        let months = text.runs.filter { $0.dateField == .month }.map(\.range)
        for month in months.reversed() where text.characters[month].last == "." {
            text.characters.remove(at: text.characters.index(before: month.upperBound))
        }
        return String(text.characters)
    }

    /// "18 déc 2026".
    var compactDay: String { compact(Date.FormatStyle(date: .abbreviated, time: .omitted)) }

    /// "18 décembre 2026", to be read out: "12 sept" would be heard as a number.
    var spokenDay: String { formatted(date: .long, time: .omitted) }
}
