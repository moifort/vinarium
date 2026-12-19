import Foundation

/// The foot of a bottle's sheet, read as Messages draws a group: each
/// housemate's comment, then their verdict said in words, the viewer's own
/// comment in its place, oldest first, the month written over the first line of
/// each month. One comment per person, as in Boukin: not a conversation.
enum WineCommentThread {
    enum Line: Hashable, Identifiable {
        /// The month the lines under it were said in.
        case month(Date)
        /// A housemate's words. `showsName` on their first line, `showsAvatar`
        /// on their last, as Messages signs a run of lines.
        case other(name: String, text: String, showsName: Bool, showsAvatar: Bool, isVerdict: Bool)
        /// The viewer's own comment.
        case mine(String)

        var id: String {
            switch self {
            case let .month(date): "month-\(date.timeIntervalSince1970)"
            case let .other(name, _, _, _, isVerdict): "\(name)-\(isVerdict ? "verdict" : "comment")"
            case .mine: "mine"
            }
        }
    }

    /// The lines, oldest first; the opinions come sorted from the server, the
    /// undated last. The viewer's own stars and heart are on the hero, so only
    /// their comment is said here.
    static func lines(
        _ opinions: [WineOpinion],
        ownerName: String?,
        calendar: Calendar = .current
    ) -> [Line] {
        var lines: [Line] = []
        var month: DateComponents?
        for opinion in opinions {
            let said: [(String, Bool)] = opinion.isMine
                ? [opinion.comment.map { ($0, false) }].compactMap(\.self)
                : [opinion.comment.map { ($0, false) }, verdict(of: opinion).map { ($0, true) }].compactMap(\.self)
            guard !said.isEmpty else { continue }
            if let date = opinion.saidAt {
                let current = calendar.dateComponents([.year, .month], from: date)
                if current != month {
                    month = current
                    lines.append(.month(calendar.date(from: current) ?? date))
                }
            }
            if opinion.isMine {
                lines.append(.mine(said[0].0))
                continue
            }
            let name = opinion.authorName ?? ownerName ?? String(localized: "Membre du foyer")
            for (index, (text, isVerdict)) in said.enumerated() {
                lines.append(.other(
                    name: name,
                    text: text,
                    showsName: index == 0,
                    showsAvatar: index == said.count - 1,
                    isVerdict: isVerdict
                ))
            }
        }
        return lines
    }

    /// A housemate's stars said in their own words, in the viewer's language: a
    /// heart is "J'ai adoré ❤️", stars are a short verdict followed by the score.
    /// Nil without stars or heart.
    static func verdict(of opinion: WineOpinion) -> String? {
        if opinion.favorite { return String(localized: "J'ai adoré ❤️") }
        guard let rating = opinion.rating else { return nil }
        let score = rating.formatted()
        return switch rating {
        case 5...: String(localized: "J'ai adoré, \(score)/5")
        case 4: String(localized: "J'ai beaucoup aimé, \(score)/5")
        case 3: String(localized: "Pas mal, \(score)/5")
        case 2: String(localized: "Bof, \(score)/5")
        default: String(localized: "Je n'ai pas aimé, \(score)/5")
        }
    }

    /// The month over a run of lines, as Messages heads a day: « Octobre 2026 ».
    static func monthTitle(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year()).capitalized(with: .current)
    }
}

extension WineOpinion {
    /// Marie's comment and heart in March 2025, Paul's stars alone, then the
    /// viewer's own comment in December 2026.
    static let previewThread: [WineOpinion] = {
        let day: (Int, Int, Int) -> Date = { y, m, d in
            Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d, hour: 19)) ?? .now
        }
        return [
            WineOpinion(
                isMine: false, authorName: "Marie", comment: "Garde-le pour un gigot d’agneau, il est superbe.",
                rating: 5, favorite: true, saidAt: day(2025, 3, 3)
            ),
            WineOpinion(isMine: false, authorName: "Paul", comment: nil, rating: 4, favorite: false, saidAt: day(2025, 3, 20)),
            WineOpinion(
                isMine: true, authorName: nil, comment: "Acheté chez Lavinia pour les 40 ans de Paul. À carafer deux heures avant.",
                rating: 4, favorite: true, saidAt: day(2026, 12, 14)
            ),
        ]
    }()
}
