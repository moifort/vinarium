import Foundation

/// The bottles just written, placed one after another: each gets a slot, a cellar
/// without slots, or stays out for later. The bottles of a wine case go together, set
/// down whole, unless the reader gives them slots. Going back shows where a bottle went
/// and moves it.
@MainActor @Observable
final class BottlePlacementViewModel {
    let bottles: [BottleToPlace]
    private(set) var index = 0
    private(set) var placements: [String: BottlePlacement] = [:]
    /// The cellar shown; nil until its slots are read.
    private(set) var plan: CellarSlots?
    /// The cellar shown could not be read, and nothing stands in its place.
    private(set) var loadFailed = false
    /// The cellar shown, nil for the primary one.
    private(set) var cellarId: String?
    private(set) var selected: String?
    private(set) var isPlacing = false
    /// Every bottle went somewhere, or waits outside.
    private(set) var isFinished = false
    /// The bottle did not go where it was asked to.
    var placeFailed = false

    /// The lines whose case is emptied: its bottles take slots one by one.
    private var unpacked: Set<Int> = []
    /// Where a case left whole starts, once bottles before it took slots of their own.
    private var caseStarts: [Int: Int] = [:]

    private let client: BottleScanClient
    private let onFinished: () -> Void

    init(
        bottles: [BottleToPlace], cellarId: String?, client: BottleScanClient,
        onFinished: @escaping () -> Void = {}
    ) {
        self.bottles = bottles
        self.cellarId = cellarId
        self.client = client
        self.onFinished = onFinished
    }

    var current: BottleToPlace? { bottles.indices.contains(index) ? bottles[index] : nil }
    /// Where the bottle shown already stands, once the reader came back to it.
    var currentPlacement: BottlePlacement? { current.flatMap { placements[$0.id] } }
    var canGoBack: Bool { index > 0 }

    /// The bottles the next tap places: the one shown, or every one left in its case.
    var group: Range<Int> {
        guard let bottle = current else { return index ..< index }
        guard isWhole else { return index ..< index + 1 }
        return index ..< (bottles[index...].firstIndex { $0.line != bottle.line } ?? bottles.count)
    }

    /// The bottle shown stands for its whole case.
    var isWhole: Bool { current.map { $0.cases > 0 && !unpacked.contains($0.line) } ?? false }

    /// Slots can still be given to the bottles of the case, or the case be left whole.
    var canUnpack: Bool { isWhole && !free.isEmpty }
    var canRepack: Bool { current.map { $0.cases > 0 && unpacked.contains($0.line) } ?? false }

    /// The cellar on screen, for its name and its kind.
    var shownCellar: CellarSummary? {
        plan?.cellars.first { $0.id == cellarId } ?? plan?.cellars.first(where: \.isPrimary)
    }

    /// The slots the bottle can take: its own one counts, when it already has one.
    var free: Set<String> {
        guard let plan, !plan.isOpen else { return [] }
        var free = Set(plan.slots.joined()).subtracting(plan.occupied)
        if let own = ownSlot { free.insert(own) }
        return free
    }

    /// The slot the bottle holds in the cellar shown.
    private var ownSlot: String? { slot(of: currentPlacement) }

    private func slot(of placement: BottlePlacement?) -> String? {
        guard case let .slot(row, column, cellar) = placement?.spot, cellar == shownCellar?.id else { return nil }
        return "\(row)\(column)"
    }

    // MARK: The cellar

    /// Reads the cellar shown. What is on screen stays while it is read again.
    func load() async {
        let asked = cellarId
        loadFailed = false
        do {
            let read = try await client.plan(asked)
            guard asked == cellarId, !Task.isCancelled else { return }
            guard let read else {
                // The remembered cellar is gone: the primary one takes over.
                cellarId = nil
                await load()
                return
            }
            plan = read
            suggest()
        } catch {
            guard asked == cellarId, !Task.isCancelled, !(error is CancellationError) else { return }
            _ = reportError(error)
            loadFailed = plan == nil
        }
    }

    func show(cellar id: String?) async {
        guard id != cellarId, !isPlacing else { return }
        cellarId = id
        plan = nil
        selected = nil
        await load()
    }

    func select(_ slot: String) {
        guard free.contains(slot), !isPlacing else { return }
        selected = slot
    }

    /// The bottle's own slot, else the one chosen while it is still free, else the
    /// first free one.
    private func suggest() {
        if let selected, free.contains(selected) { return }
        selected = ownSlot ?? plan?.firstFree
    }

    /// Gives the bottles of the case slots of their own.
    func unpack() {
        guard canUnpack, !isPlacing, let bottle = current else { return }
        unpacked.insert(bottle.line)
        suggest()
    }

    /// Leaves in the case the bottles from the one shown on.
    func repack() {
        guard canRepack, !isPlacing, let bottle = current else { return }
        unpacked.remove(bottle.line)
        caseStarts[bottle.line] = index
    }

    // MARK: Placing

    /// Puts the bottle, or its whole case, where the screen shows, then goes on to the
    /// next one.
    func place() async {
        guard !isPlacing, !group.isEmpty, let cellar = shownCellar, let plan else { return }
        let spot: BottleSpot
        let place: BottlePlace
        if plan.isOpen || isWhole {
            spot = plan.isOpen ? .open(cellarId: cellar.id) : .beside(cellarId: cellar.id)
            place = .cellar(cellar.displayName)
        } else {
            guard let selected, let column = Int(selected.dropFirst()) else { return }
            spot = .slot(row: String(selected.prefix(1)), column: column, cellarId: cellar.id)
            place = .slot(selected)
        }
        isPlacing = true
        defer { isPlacing = false }
        do {
            for bottle in bottles[group] {
                let before = placements[bottle.id]
                // Already there: the reader came back to it, or a retry finishes a case.
                if before?.spot != spot {
                    try await client.place(bottle.id, spot, before != nil)
                    if let own = slot(of: before) { self.plan?.occupied.remove(own) }
                    if case let .slot(slot) = place { self.plan?.occupied.insert(slot) }
                }
                placements[bottle.id] = BottlePlacement(
                    spot: spot, place: place, cellarName: cellar.displayName, inCase: isWhole
                )
            }
            next()
        } catch {
            _ = reportError(error)
            placeFailed = true
            // The slot may have been taken meanwhile: show what is really free.
            await load()
        }
    }

    /// Puts every bottle in a cellar without slots, where there is nothing to ask. Stops
    /// at the first one refused, left on screen to place by hand.
    func placeAll(inOpen cellar: CellarSummary) async {
        while let bottle = current {
            do {
                try await client.place(bottle.id, .open(cellarId: cellar.id), false)
            } catch {
                _ = reportError(error)
                return
            }
            placements[bottle.id] = BottlePlacement(
                spot: .open(cellarId: cellar.id), place: .cellar(cellar.displayName), cellarName: cellar.displayName,
                inCase: bottle.cases > 0
            )
            index += 1
        }
        finish()
    }

    /// The bottle stays as it is, out of the cellar or where it was put; the next one comes.
    func skip() {
        guard !isPlacing else { return }
        next()
    }

    func back() async {
        guard canGoBack, !isPlacing else { return }
        index -= 1
        if isWhole, let line = current?.line {
            // A case left whole is one step; the bottles that left it before are one each.
            let start = caseStarts[line] ?? bottles.firstIndex { $0.line == line } ?? index
            if start <= index { index = start } else { unpacked.insert(line) }
        }
        selected = nil
        if let placement = currentPlacement {
            let id = placement.spot.cellarId
            let shown = shownCellar?.id
            cellarId = id
            if shown != id { plan = nil }
        }
        suggest()
        // Read again: moving onto a slot taken meanwhile would swap the two bottles.
        await load()
    }

    /// Every bottle left waits out of the cellar.
    func finish() {
        isFinished = true
        onFinished()
    }

    private func next() {
        let following = group.upperBound
        guard following < bottles.count else { return finish() }
        index = following
        selected = nil
        suggest()
    }

    // MARK: The closing screen

    /// One line per wine, its bottles' places in the order they were given.
    var placedWines: [PlacedWine] {
        var order: [Int] = []
        var byLine: [Int: [BottleToPlace]] = [:]
        for bottle in bottles {
            if byLine[bottle.line] == nil { order.append(bottle.line) }
            byLine[bottle.line, default: []].append(bottle)
        }
        return order.compactMap { line in
            guard let group = byLine[line], let first = group.first else { return nil }
            return PlacedWine(
                id: first.id, producer: first.producer, look: first.look,
                bottles: group.count, cases: first.cases, placements: group.compactMap { placements[$0.id] }
            )
        }
    }
}
