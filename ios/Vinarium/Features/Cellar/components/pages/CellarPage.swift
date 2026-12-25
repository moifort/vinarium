import SwiftUI

/// The cave: browsed without a search, wines line up on horizontal rails by row (or
/// by cellar across every cellar), with a left-edge row tab perched above each rail.
/// A cellar without slots has one rail per kind of drink (Whisky, Rhum, Gin).
/// The wine cases standing in a cellar beside its slots come first, on a rail of their own.
/// A search leaves the rails for a grid of two columns: a card per wine found, with a line
/// per cellar holding it. A large reserve's line unfolds its card across the grid.
struct CellarPage: View {
    /// The household's cellars, in its order.
    var cellars: [CellarSummary] = []
    /// The cellar shown; nil for all of them.
    var selectedCellarId: Binding<String?> = .constant(nil)
    @Binding var search: CaveSearch
    /// The bottles step aside and only the free slots stay; it gives way to a search and
    /// comes back after it.
    var freeOnly: Binding<Bool> = .constant(false)
    /// Every bottle on screen is known: the slots left are free.
    var knowsFreeSlots = false
    var isLoading = false
    var loadFailed = false
    /// The cellar shown comes after the previous one in the strip: which side it slides in from.
    var movesForward = true
    /// The slot a bottle just landed in ("A2"), scrolled to and outlined for a moment.
    var landed: Landing?
    let cards: [CaveCuveeCard.Item]
    /// Precomputed rails supplied by the ViewModel so redraws never re-bucket slots or
    /// scan free slots in `body`; previews leave it nil and compute on demand.
    var rails: Rails? = nil
    var cuveesHasMore = false
    var cuveesLoadMoreFailed = false
    var onAction: (Action) async -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    enum Action {
        /// A bottle's page: a card's first bottle, or one picked on a reserve's map.
        case openWine(String)
        case takeOut(String)
        case prefetchCuvees(after: String)
        case loadMoreCuvees
        case showJournal
        case openFreeSlot(SlotTarget)
        /// The search field is used: what it finds needs every bottle.
        case startSearch
        /// The empty cellar's button: the bottle scanned goes there.
        case scan(CellarSummary)
        case refresh
    }

    struct Landing: Equatable {
        let cellarId: String
        /// "A2".
        let position: String
        let message: String
    }

    @State private var isSearchFocused = false

    /// How far a cellar slides to leave the screen.
    @State private var pageWidth: CGFloat = 0

    /// The card found unfolded into a reserve's map.
    @State private var unfolded: Unfolded?

    struct Unfolded: Equatable {
        let foundId: String
        let cellarId: String
    }

    var body: some View {
        cave
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .pullToRefresh { await onAction(.refresh) }
    }

    private var title: String {
        if cellars.count == 1 { return cellars[0].displayName }
        return activeCellar?.displayName ?? String(localized: "Caves")
    }

    private var singleCellar: Bool {
        cellars.count == 1 || selectedCellarId.wrappedValue != nil
    }

    private var activeCellar: CellarSummary? {
        if cellars.count == 1 { return cellars[0] }
        guard let id = selectedCellarId.wrappedValue else { return nil }
        return cellars.first { $0.id == id }
    }

    /// The cellar on screen keeps no slots: no row, no free slot.
    private var isOpenCellar: Bool { activeCellar?.isOpen == true }

    private var isSearching: Bool { search.isActive }

    // MARK: - Cave

    private var resolvedRails: Rails {
        rails ?? Rails.build(
            cards: cards,
            cellars: cellars,
            selectedCellarId: selectedCellarId.wrappedValue,
            freeOnly: freeOnly.wrappedValue,
            knowsFreeSlots: knowsFreeSlots,
            search: search
        )
    }

    private var cave: some View {
        let activeRails = resolvedRails
        return ScrollViewReader { page in
            caveScroll(activeRails)
                .onChange(of: landed) { _, landed in
                    guard let landed else { return }
                    let row = activeRails.rows.first { $0.holds(landed.position) }?.id
                    let cellar = activeRails.cellars.first { $0.id == landed.cellarId }?.id
                    let found = FoundRow.rows(of: activeRails.results ?? [], unfolded: unfolded)
                        .first { $0.cards.contains { $0.holds(landed.position, in: landed.cellarId) } }?.id
                    guard let rail = found ?? row ?? cellar else { return }
                    withAnimation(.smooth) { page.scrollTo(rail, anchor: .center) }
                }
        }
        .overlay(alignment: .bottom) {
            if let landed {
                Text(verbatim: landed.message)
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 13)
                    .background(.regularMaterial, in: .capsule)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 14)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityIdentifier("cave-landed")
            }
        }
        .animation(.smooth, value: landed)
    }

    private func caveScroll(_ activeRails: Rails) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.bottom, 7)
                // A household's only cellar is the title already.
                if cellars.count > 1 {
                    CellarStrip(cellars: cellars, selection: selectedCellarId)
                        .padding(.bottom, 7)
                }
                CaveSearchBar(
                    prompt: isOpenCellar ? "Vin, domaine" : singleCellar ? "Vin, domaine ou place (A1)" : "Vin, domaine, cave",
                    search: $search, isFocused: $isSearchFocused,
                    offer: activeRails.offer, rows: Rails.rowCount(of: activeCellar.map { [$0] } ?? cellars)
                )
                .padding(.bottom, isSearching || isSearchFocused ? 12 : 7)
                if !isSearching, !isSearchFocused {
                    if activeRails.freeSlots == .uncounted {
                        // The gap the line leaves to the bottles.
                        Color.clear.frame(height: 10)
                    } else {
                        CaveToolsLine(slots: activeRails.freeSlots, freeOnly: freeOnly)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                    }
                }
                // Each cellar is a page of its own: one slides out whole while the next slides
                // in. Sharing one stack matched rows by letter and cards by wine across
                // cellars, and each card then faded or moved on its own.
                ZStack(alignment: .topLeading) {
                    LazyVStack(alignment: .leading, spacing: 0) { content(activeRails) }
                        .modifier(StillOnArrival())
                        // The rails draw past their own bounds, over the page beside them.
                        .clipShape(PageSides())
                        .id(selectedCellarId.wrappedValue)
                        .transition(CellarSlide())
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
                .environment(\.cellarSlide, movesForward ? pageWidth : -pageWidth)
                .animation(.smooth(duration: 0.4), value: selectedCellarId.wrappedValue)
            }
            .padding(.bottom, 24)
            .animation(.snappy(duration: 0.25), value: isSearchFocused)
        }
        .scrollDismissesKeyboard(.immediately)
        .onChange(of: isSearchFocused) { _, isFocused in
            if isFocused { Task { await onAction(.startSearch) } }
        }
        .onChange(of: search) { unfolded = nil }
        .onChange(of: selectedCellarId.wrappedValue) { unfolded = nil }
        // The grid's pictures are taller than the rails': drawn ahead while the search is
        // typed, at most one per frame.
        .task(id: isSearchFocused) {
            guard isSearchFocused, foundWidth > 0 else { return }
            await CaveCardArt.prewarm(
                cards, colorScheme: colorScheme, displayScale: displayScale, skipScanned: true,
                size: CGSize(width: foundWidth, height: CaveFoundCard.artHeight(width: foundWidth))
            )
        }
    }

    /// What stands under the search field for the cellar on screen.
    @ViewBuilder
    private func content(_ activeRails: Rails) -> some View {
        if cards.isEmpty, isLoading {
            LateProgress()
                .frame(maxWidth: .infinity)
                .padding(.top, 100)
        } else if cards.isEmpty, loadFailed {
            // Pull to retry, or choose another cellar without leaving the tab.
            Color.clear.frame(height: 1)
        } else if cards.isEmpty {
            empty
                .padding(.horizontal, 20)
        } else if isSearching, activeRails.isEmpty {
            // What is not loaded yet may still hold it.
            if !cuveesHasMore {
                nothingFound
                    .padding(.horizontal, 20)
            }
        } else if let results = activeRails.results {
            foundGrid(results)
        } else if isOpenCellar {
            kindRailRows(activeRails.kinds)
        } else if singleCellar {
            if let cases = activeRails.cases { caseRail(cases) }
            singleCellarRailRows(activeRails.rows)
        } else {
            allCellarsRailRows(activeRails.cellars)
        }
        if cuveesHasMore && !cuveesLoadMoreFailed && !cards.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .accessibilityLabel(Text("Chargement de plus de vins"))
                .task { await onAction(.loadMoreCuvees) }
        }
    }

    private static let foundSpacing: CGFloat = 13

    private var foundWidth: CGFloat { max(0, ((pageWidth - 40 - Self.foundSpacing) / 2).rounded(.down)) }

    /// What a search finds, two cards on a line.
    @ViewBuilder
    private func foundGrid(_ results: [CaveFoundCard.Found]) -> some View {
        if foundWidth > 0 {
            ForEach(FoundRow.rows(of: results, unfolded: unfolded)) { row in
                HStack(alignment: .top, spacing: Self.foundSpacing) {
                    ForEach(row.cards) { found in
                        if let reserve = row.reserve, case let .wine(item, _) = found.content {
                            CaveReserveMap(
                                item: item, reserve: reserve, width: pageWidth - 40,
                                onFold: { withAnimation(.snappy) { unfolded = nil } },
                                onOpen: { id in Task { await onAction(.openWine(id)) } }
                            )
                            .transition(.opacity.combined(with: .scale(scale: reduceMotion ? 1 : 0.97)))
                        } else {
                            foundCard(found)
                                .transition(.opacity)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, Self.foundSpacing)
                .id(row.id)
            }
        }
    }

    private func foundCard(_ found: CaveFoundCard.Found) -> some View {
        CaveFoundCard(
            found: found, width: foundWidth,
            isLanded: landed.map { found.holds($0.position, in: $0.cellarId) } ?? false,
            onOpen: { id in Task { await onAction(.openWine(id)) } },
            onUnfold: { cellarId in
                withAnimation(.snappy) { unfolded = Unfolded(foundId: found.id, cellarId: cellarId) }
            },
            onTakeOut: { id in Task { await onAction(.takeOut(id)) } },
            onFill: { target in Task { await onAction(.openFreeSlot(target)) } }
        )
        .onAppear {
            if cuveesHasMore, case let .wine(item, _) = found.content {
                Task { await onAction(.prefetchCuvees(after: item.id)) }
            }
        }
    }

    /// One line of the grid: two cards, or the unfolded one alone.
    struct FoundRow: Identifiable, Equatable {
        let cards: [CaveFoundCard.Found]
        /// Set when the line is the unfolded card.
        var reserve: CaveReserveMap.Reserve?
        var id: String { "found-\(cards[0].id)" }

        /// The unfolded card waits for the line begun before it to be filled, so it leaves no
        /// hole beside a card.
        static func rows(of results: [CaveFoundCard.Found], unfolded: Unfolded?) -> [FoundRow] {
            var rows: [FoundRow] = []
            var pending: CaveFoundCard.Found?
            var waiting: FoundRow?
            for found in results {
                if found.id == unfolded?.foundId,
                   let reserve = found.lines.first(where: { $0.id == unfolded?.cellarId })?.reserve {
                    let row = FoundRow(cards: [found], reserve: reserve)
                    if pending == nil { rows.append(row) } else { waiting = row }
                } else if let first = pending {
                    rows.append(FoundRow(cards: [first, found]))
                    pending = nil
                    if let row = waiting { rows.append(row) }
                    waiting = nil
                } else {
                    pending = found
                }
            }
            if let pending { rows.append(FoundRow(cards: [pending])) }
            if let waiting { rows.append(waiting) }
            return rows
        }
    }

    @ViewBuilder
    private func singleCellarRailRows(_ rails: [RowRail]) -> some View {
        let spacing: CGFloat = rails.contains(where: \.twoLines) ? 22 : 19
        Color.clear.frame(height: 10)
        ForEach(rails) { rail in
            ZStack(alignment: .topLeading) {
                horizontalRail(rail.entries, rowId: rail.id, twoLines: rail.twoLines, leadingMargin: 14, landed: landed)
                CaveRowTab(label: rail.label)
                    .offset(y: -10)
            }
            .padding(.bottom, spacing)
            .accessibilityIdentifier("cave-row-\(rail.id)")
            .id(rail.id)
        }
    }

    /// A cellar without slots: one rail per kind of drink, its bare name above.
    @ViewBuilder
    private func kindRailRows(_ rails: [RowRail]) -> some View {
        Color.clear.frame(height: 2)
        ForEach(rails) { rail in
            titledRail(rail, title: Text(verbatim: rail.label), identifier: "cave-kind-\(rail.id)")
        }
    }

    /// The wine cases of a cellar with slots.
    private func caseRail(_ rail: RowRail) -> some View {
        titledRail(rail, title: Text("Caisses"), identifier: "cave-cases")
            .padding(.top, 2)
    }

    private func titledRail(_ rail: RowRail, title: Text, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            title
                .font(.title3.bold())
                .tracking(-0.4)
                .padding(.horizontal, 20)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(identifier)
            horizontalRail(rail.entries, rowId: rail.id, twoLines: rail.twoLines, leadingMargin: 20)
        }
        .padding(.bottom, 20)
    }

    @ViewBuilder
    private func allCellarsRailRows(_ rails: [CellarRail]) -> some View {
        Color.clear.frame(height: 2)
        ForEach(rails) { section in
            VStack(alignment: .leading, spacing: 9) {
                Button {
                    withAnimation(.snappy) { selectedCellarId.wrappedValue = section.cellar.id }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: section.cellar.displayName)
                            .font(.title3.bold())
                            .tracking(-0.4)
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20)
                .accessibilityIdentifier("cave-cellar-header-\(section.cellar.id)")

                if let note = section.note {
                    Text(note.text)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .accessibilityIdentifier("cave-cellar-note-\(section.cellar.id)")
                } else {
                    horizontalRail(
                        section.entries, rowId: section.id, twoLines: section.twoLines, leadingMargin: 20,
                        landed: landed?.cellarId == section.cellar.id ? landed : nil
                    )
                }
            }
            .padding(.bottom, 20)
            .id(section.id)
        }
    }

    @ViewBuilder
    private func horizontalRail(
        _ entries: [RailEntry], rowId: String, twoLines: Bool, leadingMargin: CGFloat, landed: Landing? = nil
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            if twoLines && !typeSize.isAccessibilitySize {
                LazyHGrid(
                    rows: [
                        GridItem(.fixed(CaveRailCard.height), spacing: 7),
                        GridItem(.fixed(CaveRailCard.height)),
                    ],
                    spacing: 10
                ) {
                    railCards(entries, rowId: rowId, landed: landed)
                }
            } else {
                LazyHStack(spacing: 10) {
                    railCards(entries, rowId: rowId, landed: landed)
                }
            }
        }
        .modifier(LandingScroll(entryId: landed.flatMap { landed in entries.first { $0.holds(landed.position) }?.id }))
        .contentMargins(.leading, leadingMargin, for: .scrollContent)
        .contentMargins(.trailing, 20, for: .scrollContent)
        .scrollClipDisabled()
    }

    private func railCards(_ entries: [RailEntry], rowId: String, landed: Landing?) -> some View {
        ForEach(entries) { entry in
            Group {
                switch entry.content {
                case let .wine(item, bottleId):
                    CaveRailCard(
                        item: item,
                        bottleId: bottleId,
                        position: entry.position,
                        count: entry.count,
                        isCase: entry.isCase,
                        rowId: rowId,
                        onOpen: { id in Task { await onAction(.openWine(id)) } },
                        onTakeOut: { Task { await onAction(.takeOut(bottleId)) } }
                    )
                    .onAppear {
                        if cuveesHasMore { Task { await onAction(.prefetchCuvees(after: item.id)) } }
                    }
                case let .free(target):
                    CaveFreeSlotCard(
                        tag: entry.position ?? "",
                        spokenPosition: entry.slots.count > 1 ? entry.position ?? "" : target.label,
                        identifier: "cave-free-slot-\(target.position)",
                        onTap: { Task { await onAction(.openFreeSlot(target)) } }
                    )
                }
            }
            .overlay {
                if let landed, entry.holds(landed.position) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.tint, lineWidth: 2.5)
                        .transition(.opacity)
                }
            }
            .transition(.cardSwap(reduceMotion: reduceMotion))
        }
    }

    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Text(verbatim: title)
                .font(.largeTitle.bold())
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("cellar-title")
            Button {
                Task { await onAction(.showJournal) }
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 18, weight: .medium))
                    .frame(width: 44, height: 44)
                    .background(Color(.secondarySystemFill), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Journal de la cave")
            .accessibilityIdentifier("cellar-journal")
        }
        .padding(.top, 6)
    }

    private var nothingFound: some View {
        ContentUnavailableView(
            "Aucune bouteille", systemImage: "magnifyingglass",
            description: Text("Retirer une étiquette ou changer le texte.")
        )
        .padding(.top, 40)
        .accessibilityIdentifier("cave-search-empty")
    }

    @ViewBuilder
    private var empty: some View {
        if let activeCellar {
            VStack(spacing: 0) {
                Image(symbol: activeCellar.filledSymbol)
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Cave vide")
                    .font(.title2.bold())
                    .padding(.top, 16)
                Text("La bouteille ira dans \(activeCellar.displayName).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
                ScanLabelButton { Task { await onAction(.scan(activeCellar)) } }
                    .padding(.top, 26)
                    .accessibilityIdentifier("cave-empty-scan")
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12)
            .padding(.top, 90)
        } else {
            ContentUnavailableView("Cave vide", systemImage: "cabinet.fill", description: Text("Ajoutez des bouteilles via le scanner"))
                .padding(.top, 60)
        }
    }

    // MARK: - Rails

    struct Rails: Equatable {
        /// The wine cases beside the slots of the cellar on screen.
        var cases: RowRail?
        let rows: [RowRail]
        let kinds: [RowRail]
        let cellars: [CellarRail]
        /// What a search finds, in the order met along the cellars; nil without a search. The
        /// rails are then empty.
        var results: [CaveFoundCard.Found]?
        /// What the line above the rails says of the slots.
        var freeSlots = FreeSlots.uncounted
        /// The tags the search field offers.
        var offer = CaveSearch.Offer()

        var isEmpty: Bool {
            cases == nil && rows.isEmpty && kinds.isEmpty && cellars.isEmpty && results?.isEmpty != false
        }

        static let empty = Rails(rows: [], kinds: [], cellars: [])

        enum FreeSlots: Equatable {
            /// A cellar without slots, or without a bottle to hide.
            case uncounted
            case full
            case count(Int)
        }

        /// Up to this many rails, a page stacks two lines on each so it is not left half empty.
        private static let fewRails = 3

        static func build(
            cards: [CaveCuveeCard.Item],
            cellars: [CellarSummary],
            selectedCellarId: String?,
            freeOnly: Bool,
            knowsFreeSlots: Bool,
            search: CaveSearch = CaveSearch(),
            year: Int = Calendar.current.component(.year, from: .now)
        ) -> Rails {
            let activeCellar: CellarSummary? = if cellars.count == 1 {
                cellars[0]
            } else if let id = selectedCellarId {
                cellars.first { $0.id == id }
            } else {
                nil
            }
            let shown = activeCellar.map { [$0] } ?? cellars
            let rowCount = rowCount(of: shown)
            let offer = search.offer(
                for: cards.map { ($0.facts, $0.slots) }, rows: rowCount,
                namesRows: activeCellar?.isOpen == false, year: year
            )
            if let filter = search.filter(rows: rowCount) {
                return Rails(
                    rows: [], kinds: [], cellars: [],
                    results: found(filter, cards: cards, shown: shown, knowsFreeSlots: knowsFreeSlots, year: year),
                    offer: offer
                )
            }
            let freeSlots = countFreeSlots(
                in: shown, cards: cards, knowsFreeSlots: knowsFreeSlots
            )
            // Checked before moving to a cellar with nothing to check: it shows its bottles.
            let freeOnly = if case .count = freeSlots { freeOnly } else { false }
            if activeCellar?.isOpen == true {
                return Rails(
                    rows: [],
                    kinds: buildKindRails(cards: cards, activeCellar: activeCellar),
                    cellars: [],
                    offer: offer
                )
            } else if cellars.count == 1 || selectedCellarId != nil {
                return Rails(
                    cases: buildCaseRail(cards: freeOnly ? [] : cards, activeCellar: activeCellar),
                    rows: buildRowRails(
                        cards: freeOnly ? [] : cards, activeCellar: activeCellar,
                        free: knowsFreeSlots ? activeCellar.map { Rails.freeSlots(of: $0, cards: cards) } ?? [] : []
                    ),
                    kinds: [],
                    cellars: [],
                    freeSlots: freeSlots,
                    offer: offer
                )
            } else {
                return Rails(
                    rows: [],
                    kinds: [],
                    cellars: freeOnly
                        ? knowsFreeSlots ? buildFreeCellarRails(cards: cards, cellars: cellars) : []
                        : buildCellarRails(cards: cards, cellars: cellars),
                    freeSlots: freeSlots,
                    offer: offer
                )
            }
        }

        /// How many rows the largest of these cellars has, named by a letter each.
        static func rowCount(of cellars: [CellarSummary]) -> Int {
            cellars.filter { !$0.isOpen }.map { min($0.rows, 26) }.max() ?? 0
        }

        /// A card per wine found in the cellars on screen, at the price of the bottle it opens,
        /// with a line per cellar. Free slots are put aside, except the only one asked for by
        /// its name.
        private static func found(
            _ filter: CaveSearch.Filter, cards: [CaveCuveeCard.Item], shown: [CellarSummary],
            knowsFreeSlots: Bool, year: Int
        ) -> [CaveFoundCard.Found] {
            let names = shown.map { CaveSearch.fold($0.displayName) }
            var ranked: [(cellar: Int, loose: Int, row: Int, col: Int, title: String, found: CaveFoundCard.Found)] = []
            for card in cards where filter.holds(card.facts, year: year) {
                var lines: [CaveFoundCard.Found.Line] = []
                var first: (cellar: Int, slot: CuveeSlot, isLoose: Bool)?
                for (index, cellar) in shown.enumerated() {
                    guard filter.holdsWords(card.facts, cellarName: names[index]) else { continue }
                    let bottles = card.slots
                        .filter { $0.cellarId == cellar.id && filter.holds($0) }
                        .sorted { ($0.row, $0.col) < ($1.row, $1.col) }
                    // Whatever the server says of a slot in a cellar that keeps none.
                    let placed = cellar.isOpen ? [] : bottles.filter(\.hasSlot)
                    let loose = cellar.isOpen ? bottles : bottles.filter { !$0.hasSlot }
                    guard let bottle = placed.first ?? loose.first else { continue }
                    if first == nil { first = (index, bottle, placed.isEmpty) }
                    lines.append(line(in: cellar, placed: placed, loose: loose.count))
                }
                guard let first else { continue }
                ranked.append((
                    first.cellar, first.isLoose ? 1 : 0, first.slot.row, first.slot.col, card.title,
                    .init(
                        id: card.id,
                        content: .wine(card.priced(first.slot.price), bottleId: first.slot.beverageId),
                        lines: lines
                    )
                ))
            }
            if knowsFreeSlots, let only = filter.onlySlot {
                for (index, cellar) in shown.enumerated() where !cellar.isOpen {
                    guard let slot = freeSlots(of: cellar, cards: cards)
                        .first(where: { $0.rowLabel == only.row && $0.colLabel == only.col }) else { continue }
                    ranked.append((
                        index, 0, slot.row, slot.col, "",
                        .init(
                            id: "free-\(cellar.id)",
                            content: .free(SlotTarget(
                                cellarId: cellar.id, cellarName: cellar.displayName,
                                rowLabel: slot.rowLabel, colLabel: slot.colLabel
                            )),
                            lines: [.init(
                                stock: CellarStock(
                                    id: cellar.id, name: cellar.displayName, rows: cellar.rows, cols: cellar.cols,
                                    slots: [slot]
                                ),
                                slots: [slot]
                            )]
                        )
                    ))
                }
            }
            return ranked
                .sorted { ($0.cellar, $0.loose, $0.row, $0.col, $0.title) < ($1.cellar, $1.loose, $1.row, $1.col, $1.title) }
                .map(\.found)
        }

        /// One cellar's share of a wine found, unfolding when the cellar is a large reserve.
        private static func line(in cellar: CellarSummary, placed: [CuveeSlot], loose: Int) -> CaveFoundCard.Found.Line {
            let slots = placed.map {
                CellarStock.Slot(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
            }
            let stock = CellarStock(
                id: cellar.id, name: cellar.displayName, rows: cellar.rows, cols: cellar.cols,
                slots: slots, slotless: loose
            )
            var line = CaveFoundCard.Found.Line(stock: stock, slots: slots, cased: cellar.isOpen ? 0 : loose)
            if case .zones = stock.plan {
                line.reserve = .init(
                    cellarId: cellar.id, name: stock.name, rows: cellar.rows, cols: cellar.cols,
                    bottles: placed.map {
                        .init(id: $0.beverageId, row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
                    }
                )
            }
            return line
        }

        /// The slots left across these cellars. Until every bottle is loaded the server's
        /// own count of each cellar stands in, so the line does not wait for them.
        private static func countFreeSlots(
            in cellars: [CellarSummary], cards: [CaveCuveeCard.Item], knowsFreeSlots: Bool
        ) -> FreeSlots {
            var free = 0
            var filled = 0
            for cellar in cellars where !cellar.isOpen {
                let slots = min(cellar.rows, 26) * cellar.cols
                let taken = knowsFreeSlots
                    ? filledSlots(of: cellar, cards: cards).count { $0 / 1000 < min(cellar.rows, 26) && $0 % 1000 < cellar.cols }
                    : min(cellar.placedCount, slots)
                free += slots - taken
                filled += taken
            }
            guard filled > 0 else { return .uncounted }
            return free == 0 ? .full : .count(free)
        }

        /// Every cellar with its free slots alone, neighbours gathered in a run. A cellar with
        /// none keeps its place and says why.
        private static func buildFreeCellarRails(
            cards: [CaveCuveeCard.Item], cellars: [CellarSummary]
        ) -> [CellarRail] {
            let isFew = cellars.count <= fewRails
            return cellars.map { cellar in
                if cellar.isOpen { return CellarRail(cellar: cellar, entries: [], twoLines: false, note: .slotless) }
                let slots = freeSlots(of: cellar, cards: cards)
                if slots.isEmpty { return CellarRail(cellar: cellar, entries: [], twoLines: false, note: .full) }
                let entries = freeEntries(slots, in: cellar, gathers: true, namesRow: true)
                let isLarge = cellar.rows > CellarStock.reserveSide || cellar.cols > CellarStock.reserveSide
                return CellarRail(cellar: cellar, entries: entries, twoLines: (isFew || isLarge) && entries.count > 2)
            }
        }

        /// The rails of a cellar without slots, one per kind: the wines by colour, then
        /// the other drinks in the order their first bottle came in; the bottles of each in
        /// that order too. A few rails stack two lines.
        private static func buildKindRails(
            cards: [CaveCuveeCard.Item], activeCellar: CellarSummary?
        ) -> [RowRail] {
            guard let cellar = activeCellar else { return [] }
            var byKind: [String: (rank: Int, entries: [RailEntry])] = [:]
            for item in cards {
                // Every bottle of the cellar is shown, whatever the server says of its slot.
                let bottles = item.slots.filter { $0.cellarId == cellar.id }.map { slot in
                    var slot = slot
                    slot.hasSlot = false
                    return slot
                }
                guard let entry = CellarPage.slotlessEntry(item, bottles, prefix: cellar.id) else { continue }
                byKind[item.kind, default: (item.kindRank, [])].entries.append(entry)
            }
            let isFew = byKind.count <= fewRails
            var ranked: [(rank: Int, row: RowRail)] = []
            for (kind, rail) in byKind {
                let entries = rail.entries.sorted(by: RailEntry.inOrder)
                ranked.append((
                    rank: rail.rank,
                    row: RowRail(id: kind, label: kind, entries: entries, twoLines: isFew && entries.count > 2)
                ))
            }
            ranked.sort { lhs, rhs in
                guard lhs.rank == rhs.rank else { return lhs.rank < rhs.rank }
                return RailEntry.inOrder(lhs.row.entries[0], rhs.row.entries[0])
            }
            return ranked.map(\.row)
        }

        /// One cellar's rails: one rail per row for small and wide cellars (column-only
        /// tags), or blocks of five rows for a large reserve (full position tags). Small
        /// cellars (few columns) stay on a single line per row; wide cellars (> 12 columns)
        /// stack two lines per rail whenever a rail holds more than two cuvées.
        private static func buildRowRails(
            cards: [CaveCuveeCard.Item], activeCellar: CellarSummary?, free slotsLeft: [CellarStock.Slot]
        ) -> [RowRail] {
            let targetId = activeCellar?.id
            let isWide = (activeCellar?.cols ?? 0) > CellarStock.reserveSide
            let isReserve = (activeCellar?.rows ?? 0) > CellarStock.reserveSide
            let blockSize = 5

            struct Bucket {
                var label: String
                var byItem: [String: (item: CaveCuveeCard.Item, slots: [CuveeSlot])] = [:]
            }

            var buckets: [Int: Bucket] = [:]
            var free: [Int: [CellarStock.Slot]] = [:]
            if let cellar = activeCellar {
                for slot in slotsLeft {
                    let key = isReserve ? slot.row / blockSize : slot.row
                    free[key, default: []].append(slot)
                    if buckets[key] == nil {
                        buckets[key] = Bucket(
                            label: isReserve
                                ? CellarPage.blockLabel(startRow: key * blockSize, totalRows: cellar.rows) : slot.rowLabel
                        )
                    }
                }
            }
            for item in cards {
                let matching = targetId.map { id in item.slots.filter { $0.cellarId == id } } ?? item.slots
                for slot in matching where slot.hasSlot {
                    let key = isReserve ? slot.row / blockSize : slot.row
                    let label: String = if isReserve {
                        CellarPage.blockLabel(startRow: key * blockSize, totalRows: activeCellar?.rows ?? (key * blockSize + blockSize))
                    } else {
                        slot.rowLabel
                    }
                    var bucket = buckets[key] ?? Bucket(label: label)
                    var pair = bucket.byItem[item.id] ?? (item, [])
                    pair.slots.append(slot)
                    bucket.byItem[item.id] = pair
                    buckets[key] = bucket
                }
            }

            return buckets.keys.sorted().compactMap { key in
                guard let bucket = buckets[key] else { return nil }
                let wines = bucket.byItem.values.flatMap { item, slots in
                    wineEntries(item, slots, prefix: "\(key)", gathers: isWide || isReserve, namesRow: isReserve)
                }
                let entries = (wines + freeEntries(
                    free[key] ?? [], in: activeCellar, gathers: isWide || isReserve, namesRow: isReserve
                ))
                .sorted(by: RailEntry.inOrder)
                guard !entries.isEmpty else { return nil }
                return RowRail(
                    id: bucket.label, label: bucket.label, entries: entries,
                    twoLines: (isWide || isReserve) && entries.count > 2
                )
            }
        }

        /// The bottles standing on no slot of a cellar that has some: the wine cases set down
        /// whole, a card per wine. None, no rail.
        private static func buildCaseRail(
            cards: [CaveCuveeCard.Item], activeCellar: CellarSummary?
        ) -> RowRail? {
            let entries = cards
                .compactMap { item in
                    CellarPage.slotlessEntry(
                        item, item.slots.filter { activeCellar == nil || $0.cellarId == activeCellar?.id },
                        prefix: "row", isCase: true
                    )
                }
                .sorted(by: RailEntry.inOrder)
            return entries.isEmpty ? nil : RowRail(id: "cases", label: "", entries: entries, twoLines: false)
        }

        /// Every cellar as its own horizontal rail, in the household's order. Up to
        /// three stack two lines each so they fill the page; from four on, only the
        /// cellars too large for a single line do.
        private static func buildCellarRails(
            cards: [CaveCuveeCard.Item], cellars: [CellarSummary]
        ) -> [CellarRail] {
            var byCellar: [String: [(item: CaveCuveeCard.Item, slots: [CuveeSlot])]] = [:]
            for item in cards {
                let grouped = Dictionary(grouping: item.slots, by: \.cellarId)
                for (cellarId, slots) in grouped {
                    byCellar[cellarId, default: []].append((item, slots))
                }
            }
            // `placedCount` counts the cellars whose bottles are on a page not loaded yet, so
            // the rails keep their lines when it arrives.
            let isFew = cellars.count { $0.placedCount > 0 || byCellar[$0.id] != nil } <= fewRails
            return cellars.compactMap { cellar in
                let pairs = byCellar[cellar.id] ?? []
                guard !pairs.isEmpty else { return nil }
                let loose = pairs.compactMap { CellarPage.slotlessEntry($0.item, $0.slots, prefix: cellar.id, isCase: !cellar.isOpen) }
                let isLarge = cellar.rows > CellarStock.reserveSide || cellar.cols > CellarStock.reserveSide
                let placed = pairs.flatMap { item, slots in
                    wineEntries(item, slots.filter(\.hasSlot), prefix: cellar.id, gathers: isLarge, namesRow: true)
                }
                let entries = placed.sorted(by: RailEntry.inOrder) + loose.sorted(by: RailEntry.inOrder)
                return CellarRail(cellar: cellar, entries: entries, twoLines: (isFew || isLarge) && entries.count > 2)
            }
        }

        /// The cellar's slots no bottle fills, in its physical order.
        private static func freeSlots(of cellar: CellarSummary, cards: [CaveCuveeCard.Item]) -> [CellarStock.Slot] {
            let filled = filledSlots(of: cellar, cards: cards)
            let rowCount = min(cellar.rows, 26)
            var result: [CellarStock.Slot] = []
            result.reserveCapacity(max(0, rowCount * cellar.cols - filled.count))
            for row in 0..<rowCount {
                let rowLabel = String(UnicodeScalar(UInt8(65 + row)))
                let base = row * 1000
                for col in 0..<cellar.cols where !filled.contains(base + col) {
                    result.append(CellarStock.Slot(row: row, col: col, rowLabel: rowLabel, colLabel: col + 1))
                }
            }
            return result
        }

        /// Each filled slot as `row * 1000 + col`.
        private static func filledSlots(of cellar: CellarSummary, cards: [CaveCuveeCard.Item]) -> Set<Int> {
            var filled = Set<Int>()
            for card in cards {
                for slot in card.slots where slot.cellarId == cellar.id && slot.hasSlot {
                    filled.insert(slot.row * 1000 + slot.col)
                }
            }
            return filled
        }

        /// One card per bottle, each at its own slot, or in a large cellar per run of
        /// neighbours of the same wine bought at the same price. Only a search gathers a
        /// wine's slots on one card.
        private static func wineEntries(
            _ item: CaveCuveeCard.Item, _ slots: [CuveeSlot], prefix: String, gathers: Bool, namesRow: Bool
        ) -> [RailEntry] {
            Dictionary(grouping: slots, by: \.price).flatMap { price, bottles in
                let priced = item.priced(price)
                let ordered = bottles.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
                let stockSlots = ordered.map {
                    CellarStock.Slot(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
                }
                let runs = gathers ? CellarStock.runGroups(stockSlots) : stockSlots.map { [$0] }
                var next = 0
                return runs.map { run in
                    // The runs follow the slots' order: each opens the bottle standing first in it.
                    let bottleId = ordered[next].beverageId
                    next += run.count
                    return RailEntry(
                        id: "\(prefix)-\(item.id)-\(bottleId)", content: .wine(priced, bottleId: bottleId), slots: run,
                        position: namesRow ? CellarStock.runLabel(run) : CellarStock.columnLabel(run)
                    )
                }
            }
        }

        /// One card per free slot, or per run of neighbours where a row holds too many of them.
        /// Its tag is the column alone under a row's tab, the whole position elsewhere.
        private static func freeEntries(
            _ slots: [CellarStock.Slot], in cellar: CellarSummary?, gathers: Bool, namesRow: Bool
        ) -> [RailEntry] {
            guard let cellar, !slots.isEmpty else { return [] }
            let groups = gathers ? CellarStock.runGroups(slots) : slots.map { [$0] }
            return groups.map { group in
                let first = group[0]
                return RailEntry(
                    id: "free-\(first.rowLabel)\(first.colLabel)",
                    content: .free(SlotTarget(
                        cellarId: cellar.id, cellarName: cellar.displayName,
                        rowLabel: first.rowLabel, colLabel: first.colLabel
                    )),
                    slots: group,
                    position: namesRow ? CellarStock.runLabel(group) : CellarStock.columnLabel(group)
                )
            }
        }
    }

    struct RailEntry: Identifiable, Equatable {
        let id: String
        let content: Content
        let slots: [CellarStock.Slot]
        /// Its one tag: a slot, or a run of neighbours in a large cellar; nil without slots.
        let position: String?
        /// How many bottles without a slot the card stands for; their `slots` only order them.
        var count: Int? = nil
        /// They stand in a wine case, beside the slots of their cellar.
        var isCase = false

        enum Content: Equatable {
            case wine(CaveCuveeCard.Item, bottleId: String)
            /// A free slot, or in a reserve the first of a run of them.
            case free(SlotTarget)
        }

        private var title: String {
            if case let .wine(item, _) = content { return item.title }
            return ""
        }

        /// The bottle's slot is "A2" as the server writes it.
        func holds(_ position: String) -> Bool {
            count == nil && slots.contains { "\($0.rowLabel)\($0.colLabel)" == position }
        }

        /// The order met along the cellar.
        static func inOrder(_ lhs: RailEntry, _ rhs: RailEntry) -> Bool {
            (lhs.slots[0].row, lhs.slots[0].col, lhs.title) < (rhs.slots[0].row, rhs.slots[0].col, rhs.title)
        }
    }

    struct RowRail: Identifiable, Equatable {
        let id: String
        let label: String
        let entries: [RailEntry]
        let twoLines: Bool

        func holds(_ position: String) -> Bool { entries.contains { $0.holds(position) } }
    }

    struct CellarRail: Identifiable, Equatable {
        let cellar: CellarSummary
        let entries: [RailEntry]
        let twoLines: Bool
        var note: Note?
        var id: String { cellar.id }

        /// Why a cellar shows no free slot.
        enum Note: Equatable {
            case full, slotless

            var text: LocalizedStringKey {
                switch self {
                case .full: "Cave pleine"
                case .slotless: "Sans emplacement numéroté"
                }
            }
        }
    }

    /// A wine's bottles standing without a slot, as one card with their count, at the price
    /// of the bottle it opens.
    private static func slotlessEntry(
        _ item: CaveCuveeCard.Item, _ slots: [CuveeSlot], prefix: String, isCase: Bool = false
    ) -> RailEntry? {
        let ordered = slots.filter { !$0.hasSlot }.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
        guard let first = ordered.first else { return nil }
        return RailEntry(
            id: "\(prefix)-loose-\(item.id)", content: .wine(item.priced(first.price), bottleId: first.beverageId),
            slots: ordered.map { .init(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) },
            position: nil, count: ordered.count, isCase: isCase
        )
    }

    private static func blockLabel(startRow: Int, totalRows: Int) -> String {
        let endRow = min(startRow + 4, max(startRow, totalRows - 1))
        let name: (Int) -> String = { row in
            row < 26 ? String(UnicodeScalar(UInt8(65 + row))) : "\(row + 1)"
        }
        return startRow == endRow ? name(startRow) : "\(name(startRow))–\(name(endRow))"
    }
}

extension AnyTransition {
    static func cellarUpdate(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .opacity.combined(with: .offset(y: 6)).combined(with: .scale(scale: 0.97))
    }

    /// Keep a replaced slot opaque behind its new card to avoid a flash of the ground.
    static func cardSwap(reduceMotion: Bool) -> AnyTransition {
        .asymmetric(
            insertion: .cellarUpdate(reduceMotion: reduceMotion).animation(.easeOut(duration: 0.24)),
            removal: .opacity.animation(.easeOut(duration: 0.06).delay(0.24))
        )
    }
}

extension Transaction {
    /// Let a fast network update animate independently of the page's arrival.
    @Entry var isCellarRefresh = false
}

private extension EnvironmentValues {
    /// The width a cellar slides over, negative towards the one before it in the strip.
    @Entry var cellarSlide: CGFloat = 0
}

/// One cellar pushes the other aside, in the order of the strip. Both stay opaque: a
/// cross-fade of two pages of cards blinks to the page's ground halfway.
private struct CellarSlide: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(Slide(phase: phase))
    }

    /// The side is read from the environment: the page leaving keeps the transition of its
    /// last redraw, which knows nothing of the cellar it leaves for.
    private struct Slide: ViewModifier {
        let phase: TransitionPhase
        @Environment(\.cellarSlide) private var slide
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        func body(content: Content) -> some View {
            content
                // The page moves as one: without it each rail takes the offset for itself,
                // under `StillOnArrival`, and jumps to its place while the page's edge slides.
                .geometryGroup()
                .offset(x: reduceMotion ? 0 : -phase.value * slide)
                .opacity(reduceMotion && !phase.isIdentity ? 0 : 1)
                .allowsHitTesting(phase.isIdentity)
        }
    }
}

/// A cellar slides in as one drawing: while it does, the rows and cards its lazy stacks
/// create do not fade in by themselves. Afterwards a slot filled or freed animates.
private struct StillOnArrival: ViewModifier {
    @State private var hasArrived = false

    func body(content: Content) -> some View {
        content
            .transaction { transaction in
                guard !hasArrived, !transaction.isCellarRefresh else { return }
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
            .task {
                try? await Task.sleep(for: .milliseconds(450))
                hasArrived = true
            }
    }
}

/// Cuts a page at the screen's sides only: its height is still settling as it slides.
private struct PageSides: Shape {
    func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: 0, dy: -4000)) }
}

/// A loader that waits before it shows, so a quick answer brings no flash of it.
private struct LateProgress: View {
    @State private var isShown = false

    var body: some View {
        ProgressView()
            .opacity(isShown ? 1 : 0)
            .task {
                try? await Task.sleep(for: .milliseconds(300))
                withAnimation(.easeOut(duration: 0.2)) { isShown = true }
            }
    }
}

/// Brings the card a bottle just landed on into its rail's view.
private struct LandingScroll: ViewModifier {
    let entryId: String?

    func body(content: Content) -> some View {
        ScrollViewReader { rail in
            content.onChange(of: entryId) { _, entryId in
                guard let entryId else { return }
                withAnimation(.smooth) { rail.scrollTo(entryId, anchor: .center) }
            }
        }
    }
}

#Preview("Toutes les caves") {
    @Previewable @State var search = CaveSearch()
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.previews, search: $search,
            cards: CaveCuveeCard.Item.previews
        )
    }
}

#Preview("Toutes les caves, places libres") {
    @Previewable @State var search = CaveSearch()
    @Previewable @State var freeOnly = true
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.previews + [.cupboard], search: $search,
            freeOnly: $freeOnly, knowsFreeSlots: true, cards: CaveCuveeCard.Item.previews
        )
    }
}

#Preview("Une cave") {
    @Previewable @State var search = CaveSearch()
    @Previewable @State var selected: String? = "bas"
    @Previewable @State var freeOnly = false
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.previews, selectedCellarId: $selected, search: $search,
            freeOnly: $freeOnly, knowsFreeSlots: true,
            cards: CellarCuvee.previews.map { cuvee in
                CaveCuveeCard.Item(
                    cuvee: CellarCuvee(key: cuvee.key, wine: cuvee.wine, slots: cuvee.slots.filter { $0.cellarId == "bas" })
                )
            }.filter { !$0.slots.isEmpty }
        )
    }
}

#Preview("Caisses") {
    @Previewable @State var search = CaveSearch()
    @Previewable @State var selected: String? = "bas"
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.previews, selectedCellarId: $selected, search: $search,
            knowsFreeSlots: true, cards: CaveCuveeCard.Item.withCases
        )
    }
}

#Preview("Recherche dans toutes les caves") {
    @Previewable @State var search = CaveSearch(tags: [.drink(.white), .moment(.ready)])
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.previews, search: $search, cards: CaveCuveeCard.Item.previews
        )
    }
}

#Preview("Recherche sans résultat") {
    @Previewable @State var search = CaveSearch(tags: [.drink(.white)], text: "talbot")
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.previews, search: $search, cards: CaveCuveeCard.Item.previews
        )
    }
}

#Preview("Sans emplacement") {
    @Previewable @State var search = CaveSearch()
    @Previewable @State var selected: String? = CellarSummary.cupboard.id
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.withCupboard, selectedCellarId: $selected, search: $search,
            knowsFreeSlots: true, cards: CaveCuveeCard.Item.cupboard
        )
    }
}

#Preview("Sans emplacement, vins par couleur") {
    @Previewable @State var search = CaveSearch()
    @Previewable @State var selected: String? = CellarSummary.cupboard.id
    NavigationStack {
        CellarPage(
            cellars: CellarSummary.withCupboard, selectedCellarId: $selected, search: $search,
            knowsFreeSlots: true, cards: CaveCuveeCard.Item.wineCupboard
        )
    }
}

#Preview("Cave vide") {
    @Previewable @State var search = CaveSearch()
    NavigationStack {
        CellarPage(search: $search, cards: [])
    }
}
