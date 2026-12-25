import Foundation

extension WineDetailView {
    /// The bottle's life, oldest first, from what is on record: how it came (given by
    /// someone, or bought, with its day and price), each move the cellar journal kept
    /// (a removal and a placement on the same day read as one move), then the present.
    /// A bottle still in the cellar ends on today, one that left on how it left: tasted,
    /// given, or taken out. The drinking window closes either story when one of its years
    /// is known: how long is left in the cellar, its bare years once out of it.
    /// Empty when nothing is known of it. Each step carries its full day for the unfolded
    /// story and a short one for the strip: the day and month within the current year,
    /// the month and year before it.
    /// `cellars` are the household's, to tell when a slot must name its own.
    static func timeline(_ detail: UserWineDetail, cellars: [CellarSummary] = [], now: Date = .now) -> [WineTimeline.Step] {
        let steps = history(detail, cellars: cellars, now: now)
        guard !steps.isEmpty else { return [] }
        let inCellar = detail.cellar.map { $0.dateOut == nil } ?? false
        let window = inCellar
            ? drinkingWindow(from: detail.drinkFrom, until: detail.drinkUntil, now: now)
            : recordedWindow(from: detail.drinkFrom, until: detail.drinkUntil)
        return steps + [window].compactMap(\.self)
    }

    /// What happened to the bottle, up to today or to how it left.
    private static func history(_ detail: UserWineDetail, cellars: [CellarSummary], now: Date) -> [WineTimeline.Step] {
        let calendar = Calendar.current
        let day: (Date) -> String = { $0.compactDay }
        let shortDay: (Date) -> String = { date in
            calendar.isDate(date, equalTo: now, toGranularity: .year)
                ? date.compact(.dateTime.day().month(.abbreviated))
                : date.compact(.dateTime.month(.abbreviated).year())
        }
        let joined: ([String?]) -> String? = { parts in
            let kept = parts.compactMap { $0 }.filter { !$0.isEmpty }
            return kept.isEmpty ? nil : kept.joined(separator: " · ")
        }
        let inCellar = detail.cellar.map { $0.dateOut == nil } ?? false
        let stop: (CellarMove) -> WineTimeline.Step.Stop = { move in
            .init(place: move.place, cellar: move.cellar?.shown(at: move.place, among: cellars.map(\.id)))
        }
        var steps: [WineTimeline.Step] = []

        // How it came.
        if let (date, giver) = detail.acquisition {
            let price = detail.shownPrice.map(Money.glued)
            if let giver {
                steps.append(.init(
                    id: "acquired",
                    symbol: "gift",
                    title: String(localized: "Offerte par \(giver)"),
                    short: String(localized: "Reçue"),
                    occurredAt: date,
                    date: day(date),
                    shortDate: shortDay(date),
                    detail: price.map { String(localized: "Valeur \($0)") }
                ))
            } else {
                steps.append(.init(
                    id: "acquired",
                    symbol: "bag",
                    title: String(localized: "Achetée"),
                    short: String(localized: "Achat"),
                    occurredAt: date,
                    date: day(date),
                    shortDate: shortDay(date),
                    detail: price.flatMap { joined([String(localized: "Prix d'achat"), $0]) }
                ))
            }
        }

        // The cellar journal; a wine placed before the journal existed still has its slot.
        // A move writes its removal and its placement at the same instant: the removal first.
        var moves = detail.moves.sorted {
            $0.date != $1.date ? $0.date < $1.date : ($0.kind == .removed && $1.kind == .placed)
        }
        let recordedCellar = cellars.first { $0.id == detail.cellar?.cellarId }
            .flatMap { MovementCellar(id: $0.id, name: $0.name) }
        if moves.isEmpty, let cellar = detail.cellar {
            moves = [CellarMove(kind: .placed, date: cellar.dateIn, place: cellar.recordedPlace, cellar: recordedCellar)]
        }
        // Older bottles have cellar dates but no journal entry for their exit.
        if let cellar = detail.cellar, let date = cellar.dateOut, moves.last?.kind != .removed {
            moves.append(CellarMove(kind: .removed, date: date, place: cellar.recordedPlace, cellar: recordedCellar))
        }
        // A gift or a bare removal ends the story. A dated tasting keeps the
        // removal in the journal, even when both occurred at the same instant.
        var exit: CellarMove?
        if !inCellar, moves.last?.kind == .removed,
           detail.gift != nil || detail.consumption?.consumedDate == nil {
            exit = moves.removeLast()
        }
        var index = 0
        while index < moves.count {
            let move = moves[index]
            let next = index + 1 < moves.count ? moves[index + 1] : nil
            if move.kind == .removed, let next, next.kind == .placed,
               calendar.isDate(move.date, inSameDayAs: next.date) {
                let by = next.byName ?? move.byName
                let slot: WineTimeline.Step.Slot? = switch (move.place.isEmpty, next.place.isEmpty) {
                case (false, false): .move(from: stop(move), to: stop(next))
                case (true, false): .single(stop(next))
                case (false, true): .single(stop(move))
                case (true, true): nil
                }
                steps.append(.init(
                    id: "move-\(index)",
                    symbol: "arrow.left.arrow.right",
                    title: by.map { String(localized: "Déplacée par \($0)") } ?? String(localized: "Déplacée"),
                    short: String(localized: "Déplacée"),
                    occurredAt: next.date,
                    date: day(next.date),
                    shortDate: shortDay(next.date),
                    slot: slot
                ))
                index += 2
                continue
            }
            if move.kind == .placed {
                steps.append(.init(
                    id: "in-\(index)",
                    symbol: "tray.and.arrow.down",
                    title: String(localized: "Entrée en cave"),
                    short: String(localized: "Entrée"),
                    occurredAt: move.date,
                    date: day(move.date),
                    shortDate: shortDay(move.date),
                    detail: joined([move.byName]),
                    slot: move.place.isEmpty ? nil : .single(stop(move))
                ))
            } else {
                steps.append(.init(
                    id: "out-\(index)",
                    symbol: "tray.and.arrow.up",
                    title: String(localized: "Sortie de la cave"),
                    short: String(localized: "Sortie"),
                    occurredAt: move.date,
                    date: day(move.date),
                    shortDate: shortDay(move.date),
                    detail: joined([move.byName]),
                    slot: move.place.isEmpty ? nil : .single(stop(move))
                ))
            }
            index += 1
        }

        // A planned group is not a tasting. Keep an undated rating or
        // company on its own row once the bottle is out of the cellar.
        if let consumption = detail.consumption {
            let tasted = consumption.consumedDate
            if tasted != nil || (!inCellar && (consumption.rating != nil || consumption.contacts?.isEmpty == false)) {
                let endsHistory = !inCellar && detail.gift == nil && (tasted != nil || exit == nil)
                steps.append(.init(
                    id: "tasted",
                    symbol: "wineglass",
                    title: String(localized: "Dégustée"),
                    occurredAt: tasted,
                    date: tasted.map(day),
                    shortDate: tasted.map(shortDay),
                    state: endsHistory ? .current : .past
                ))
                if endsHistory { return steps }
            }
        }

        // The present.
        if inCellar {
            let since = detail.cellar.map { timeInCellar(since: $0.dateIn, now: now) }
            steps.append(.init(
                id: "today",
                symbol: "wine.cellar",
                title: String(localized: "Aujourd’hui"),
                occurredAt: now,
                date: day(now),
                shortDate: shortDay(now),
                detail: since,
                state: .current
            ))
        } else if let gift = detail.gift {
            let exitSlot = exit.flatMap { $0.place.isEmpty ? nil : WineTimeline.Step.Slot.single(stop($0)) }
            steps.append(.init(
                id: "end",
                symbol: "gift",
                title: gift.recipientName.map { String(localized: "Offerte à \($0)") } ?? String(localized: "Offerte"),
                short: String(localized: "Offerte"),
                occurredAt: gift.giftedDate,
                date: day(gift.giftedDate),
                shortDate: shortDay(gift.giftedDate),
                detail: exitSlot == nil ? nil : String(localized: "Sortie de la cave"),
                slot: exitSlot,
                state: .current
            ))
        } else if let exit {
            steps.append(.init(
                id: "end",
                symbol: "tray.and.arrow.up",
                title: String(localized: "Sortie de la cave"),
                short: String(localized: "Sortie"),
                occurredAt: exit.date,
                date: day(exit.date),
                shortDate: shortDay(exit.date),
                detail: joined([exit.byName]),
                slot: exit.place.isEmpty ? nil : .single(stop(exit)),
                state: .current
            ))
        }
        return steps
    }

    /// The drinking window as the story's last step: its years under the glass on the
    /// strip, how long is left on its row, and how much of it has gone round the glass.
    /// Nothing when neither year is known; never a year that is not on record.
    static func drinkingWindow(from: Int?, until: Int?, now: Date = .now) -> WineTimeline.Step? {
        guard let span = windowSpan(from: from, until: until) else { return nil }
        let year = Calendar.current.component(.year, from: now)
        let left: String = if let from, year < from {
            String(localized: "À ouvrir à partir de \(String(from))")
        } else if let until, year > until {
            String(localized: "Garde dépassée")
        } else if let until, year == until {
            String(localized: "Dernière année de garde")
        } else if let until {
            String(localized: "Encore \(until - year) ans de garde")
        } else {
            String(localized: "Prête à déguster")
        }
        let progress: Double? = if let from, let until {
            until > from
                ? min(max(Double(year - from) / Double(until - from), 0), 1)
                : (year >= until ? 1 : 0)
        } else {
            nil
        }
        return .init(
            id: "window",
            symbol: "wineglass",
            title: String(localized: "Dégustation"),
            date: left,
            shortDate: span,
            state: .window(progress: progress)
        )
    }

    /// The window of a bottle out of the cellar: its years alone, as nothing is left to
    /// count down to, and no arc round the glass.
    private static func recordedWindow(from: Int?, until: Int?) -> WineTimeline.Step? {
        windowSpan(from: from, until: until).map {
            .init(
                id: "window",
                symbol: "wineglass",
                title: String(localized: "Garde"),
                date: $0,
                shortDate: $0,
                state: .window(progress: nil)
            )
        }
    }

    /// "2021 – 2034", or the one year known. Nil when neither is, or when they are reversed.
    private static func windowSpan(from: Int?, until: Int?) -> String? {
        switch (from, until) {
        case let (from?, until?): until < from ? nil : "\(String(from)) – \(String(until))"
        case let (nil, until?): String(localized: "Jusqu’en \(String(until))")
        case let (from?, nil): String(localized: "Dès \(String(from))")
        case (nil, nil): nil
        }
    }
}
