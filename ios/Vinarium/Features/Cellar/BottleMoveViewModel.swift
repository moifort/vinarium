import SwiftUI

/// A bottle flying from one slot to another, and the one it trades with coming back.
struct MoveFlight: Identifiable, Equatable, Sendable {
    let id: UUID
    let legs: [Leg]

    struct Leg: Equatable, Sendable {
        let bottle: MoveBottle
        let from: GridSlot
        let to: GridSlot
        /// The bottle being moved, above the one it trades with.
        let isLeading: Bool
    }

    static let duration = Duration.milliseconds(460)
}

/// Moves a bottle, or fills a free slot. A tap moves it at once on screen; the server is
/// told once the time to undo is over, so undoing writes nothing.
@MainActor
@Observable
final class BottleMoveViewModel {
    enum Purpose: Equatable {
        /// A bottle looks for its place.
        case place(MoveBottle, from: MovePlace)
        /// A free slot looks for its bottle.
        case fill(SlotTarget)
    }

    enum Phase: Equatable {
        case choosing
        /// Done on screen, and still only there.
        case moved(BottleMove)
        case writing(BottleMove)
        /// On its way back: the move was refused.
        case returning
        case finished(BottleMove)
    }

    private(set) var phase = Phase.choosing
    private(set) var cellars: [CellarSummary]
    /// The cellar asked for, nil for the primary.
    private(set) var cellarId: String?
    private(set) var loadFailed = false
    private(set) var flight: MoveFlight?
    /// The slot chosen was taken meanwhile: the exchange to offer instead.
    private(set) var taken: BottleMove?
    /// How long a move can be undone.
    let undoDelay: Duration
    let errors = ErrorPresenter()

    var freeOnly = false
    var search = ""
    var isSearching = false {
        didSet {
            search = ""
            if isSearching { freeOnly = false }
        }
    }

    private let purpose: Purpose
    private let client: BottleMoveClient
    private let sleep: @Sendable (Duration) async throws -> Void
    /// The bottle being moved and where it stands. Nil when a slot looks for its bottle.
    private var moving: MoveBottle?
    private var source: MovePlace?
    private var grids: [String: MoveGrid] = [:]
    private var gridsBefore: [String: MoveGrid] = [:]
    private var countdown: Task<Void, Never>?

    /// The slot is read again this long before the move is written.
    private static let checkLead = Duration.milliseconds(700)

    init(
        purpose: Purpose,
        cellars: [CellarSummary] = [],
        initialCellarId: String? = nil,
        client: BottleMoveClient = .live,
        undoDelay: Duration = .milliseconds(1800),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.purpose = purpose
        self.cellars = cellars
        self.client = client
        self.undoDelay = undoDelay
        self.sleep = sleep
        switch purpose {
        case let .place(bottle, from):
            moving = bottle
            source = from
            if let initialCellarId {
                cellarId = initialCellarId
            } else {
                // A cellar without slots has none to offer its own bottle: another one opens.
                let isOpen = cellars.first { $0.id == from.cellarId }?.isOpen ?? (from.slot == nil)
                cellarId = isOpen
                    ? cellars.first { !$0.isOpen }?.id
                    : from.cellarId.isEmpty ? nil : from.cellarId
            }
        case let .fill(target):
            cellarId = initialCellarId ?? target.cellarId
        }
    }

    // MARK: - What is shown

    var shownCellar: CellarSummary? {
        cellars.first { $0.id == cellarId } ?? cellars.first(where: \.isPrimary)
    }

    var grid: MoveGrid? { shownCellar.flatMap { grids[$0.id] } }

    /// The free slot to fill, when that is what was asked.
    var target: MovePlace? {
        guard case let .fill(target) = purpose else { return nil }
        return MovePlace(
            cellarId: target.cellarId, slot: GridSlot(rowLabel: target.rowLabel, colLabel: target.colLabel)
        )
    }

    /// The move shown as done, until it is written or undone.
    var pending: BottleMove? {
        switch phase {
        case let .moved(move), let .writing(move), let .finished(move): move
        case .choosing, .returning: nil
        }
    }

    /// The bottle ringed: the one being moved, or put in the free slot.
    var ringedBottleId: String? { pending?.bottle.id ?? moving?.id }

    /// Where the bottle to move stands.
    var origin: MovePlace? { pending?.from ?? source }

    var rows: [MoveGrid.Row] {
        guard let grid else { return [] }
        let kept = [pending?.to, taken?.to].compactMap(\.self).first { $0.cellarId == grid.cellar.id }?.slot
        return grid.shownRows(freeOnly: freeOnly, search: search, keeping: kept)
    }

    var route: MoveRoute {
        let here = MoveRoute.End.choosing(cellarId: shownCellar?.id)
        if let pending {
            return MoveRoute(
                from: .known(pending.from), to: .known(pending.to),
                isExchange: pending.traded != nil, cellars: cellars
            )
        }
        return MoveRoute(
            from: source.map(MoveRoute.End.known) ?? here,
            to: target.map(MoveRoute.End.known) ?? here,
            cellars: cellars
        )
    }

    /// A place as a sentence reads it: "A01", or the cellar's name when it has no slot.
    func text(of place: MovePlace) -> String {
        place.slot?.label ?? cellars.first { $0.id == place.cellarId }?.displayName ?? ""
    }

    // MARK: - Reading

    func show(_ id: String?) {
        guard phase == .choosing, id != shownCellar?.id else { return }
        cellarId = id
        freeOnly = false
        isSearching = false
        loadFailed = false
        taken = nil
        flight = nil
    }

    func load() async {
        guard grid == nil else { return }
        loadFailed = false
        do {
            let asked = cellarId
            guard let fresh = try await client.grid(asked) else {
                // Deleted since the cellars were read: the primary one shows.
                if asked == cellarId { cellarId = nil }
                return
            }
            guard !Task.isCancelled, phase == .choosing else { return }
            receive(fresh)
        } catch {
            guard !Task.isCancelled else { return }
            _ = reportError(error)
            loadFailed = true
        }
    }

    private func receive(_ fresh: MoveGrid) {
        cellars = fresh.cellars
        grids[fresh.cellar.id] = fresh
        // The cellar is right about where the bottle stands, not the page that opened this one.
        guard let id = moving?.id, let place = fresh.place(of: id) else { return }
        source = place
        moving = place.slot.flatMap { fresh.slots[$0] } ?? fresh.loose.first { $0.id == id }
    }

    // MARK: - Moving

    /// A slot tapped: a free one takes the bottle, another bottle trades places with it, and
    /// another bottle of the same wine becomes the one to move.
    func tap(_ slot: GridSlot) {
        guard phase == .choosing, let grid else { return }
        taken = nil
        let place = MovePlace(cellarId: grid.cellar.id, slot: slot)
        let there = grid.slots[slot]
        if let target {
            guard let there, place != target else { return }
            begin(BottleMove(bottle: there, from: place, to: target, traded: grids[target.cellarId]?.bottle(at: target)))
        } else if let moving, let source, there?.id != moving.id {
            if let there, there.isSameWine(as: moving) {
                self.moving = there
                self.source = place
            } else {
                begin(BottleMove(bottle: moving, from: source, to: place, traded: there))
            }
        }
    }

    /// A bottle without a slot goes to the free one.
    func take(_ bottle: MoveBottle) {
        guard phase == .choosing, let target, let grid else { return }
        taken = nil
        begin(BottleMove(
            bottle: bottle, from: MovePlace(cellarId: grid.cellar.id), to: target,
            traded: grids[target.cellarId]?.bottle(at: target)
        ))
    }

    /// The bottle goes into the cellar shown, which keeps no slots.
    func store() {
        guard phase == .choosing, let grid, grid.cellar.isOpen, let moving, let source,
              source.cellarId != grid.cellar.id else { return }
        begin(BottleMove(bottle: moving, from: source, to: MovePlace(cellarId: grid.cellar.id)))
    }

    func undo() {
        guard case let .moved(move) = phase else { return }
        countdown?.cancel()
        giveBack(move)
        phase = .choosing
    }

    /// Trades with the bottle found in the slot chosen.
    func exchange() {
        guard phase == .choosing, let move = taken else { return }
        taken = nil
        begin(move)
    }

    func dismissTaken() { taken = nil }

    /// Writes the move without waiting: the screen, or the app, is going away.
    func writeNow() {
        guard case let .moved(move) = phase else { return }
        countdown?.cancel()
        countdown = Task { await write(move, seen: { await self.reread(move) }) }
    }

    private func begin(_ move: BottleMove) {
        let shown = rows
        gridsBefore = grids
        for id in grids.keys { grids[id]?.apply(move) }
        flight = takeOff(move, among: shown)
        phase = .moved(move)
        AccessibilityNotification.Announcement(
            String(localized: "Bouteille déplacée de \(text(of: move.from)) en \(text(of: move.to))")
        ).post()
        countdown = Task {
            guard await pause(undoDelay - Self.checkLead) else { return }
            let rereadTask = Task { await self.reread(move) }
            guard await pause(min(Self.checkLead, undoDelay)) else {
                rereadTask.cancel()
                return
            }
            await write(move, seen: { await rereadTask.value })
        }
    }

    /// Puts everything back where it stood.
    private func giveBack(_ move: BottleMove) {
        let shown = rows
        grids = gridsBefore
        flight = takeOff(BottleMove(bottle: move.bottle, from: move.to, to: move.from, traded: move.traded), among: shown)
    }

    /// The bottles fly when both slots are on screen before they leave.
    private func takeOff(_ move: BottleMove, among rows: [MoveGrid.Row]) -> MoveFlight? {
        guard let shown = shownCellar?.id, move.from.cellarId == shown, move.to.cellarId == shown,
              let from = move.from.slot, let to = move.to.slot,
              [from, to].allSatisfy({ slot in rows.contains { $0.row == slot.row && $0.slots.contains(slot) } })
        else { return nil }
        var legs = [MoveFlight.Leg(bottle: move.bottle, from: from, to: to, isLeading: true)]
        if let traded = move.traded { legs.append(.init(bottle: traded, from: to, to: from, isLeading: false)) }
        return MoveFlight(id: UUID(), legs: legs)
    }

    /// The cellar the bottle goes to, read again: it may be shared, and a slot filled since
    /// would trade its bottle without a word. A read that fails stops nothing.
    private func reread(_ move: BottleMove) async -> MoveGrid? {
        guard move.to.slot != nil else { return nil }
        return try? await client.grid(move.to.cellarId)
    }

    private func write(_ move: BottleMove, seen: () async -> MoveGrid?) async {
        phase = .writing(move)
        if let seen = await seen(), let there = seen.bottle(at: move.to),
           there.id != move.traded?.id, there.id != move.bottle.id {
            giveBack(move)
            if flight != nil {
                phase = .returning
                _ = await pause(MoveFlight.duration)
                flight = nil
            }
            receive(seen)
            if shownCellar?.id != move.to.cellarId {
                cellarId = move.to.cellarId
                freeOnly = false
                isSearching = false
            }
            phase = .choosing
            taken = BottleMove(bottle: move.bottle, from: source ?? move.from, to: move.to, traded: there)
            return
        }
        do {
            try await client.move(move.bottle.id, move.to)
            phase = .finished(move)
        } catch {
            // The answer may be all that was lost: the cellar tells.
            let after = try? await client.grid(move.to.cellarId)
            if let after, after.place(of: move.bottle.id) == move.to {
                phase = .finished(move)
                return
            }
            giveBack(move)
            phase = .choosing
            errors.message = reportError(error)
        }
    }

    /// False when the wait was cut short.
    private func pause(_ duration: Duration) async -> Bool {
        guard duration > .zero else { return !Task.isCancelled }
        do {
            try await sleep(duration)
            return !Task.isCancelled
        } catch {
            return false
        }
    }
}
