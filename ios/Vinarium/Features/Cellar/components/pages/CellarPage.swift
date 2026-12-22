import SwiftUI

/// The cave: browsed without a search, wines line up on horizontal rails by row (or
/// by cellar across every cellar), with a left-edge row tab perched above each rail.
/// A cellar without slots has one rail per kind of drink (Whisky, Rhum, Gin).
/// Typing a search switches to the two-column grid with mini-plans and unfoldable
/// reserve maps.
struct CellarPage: View {
    @Binding var displayMode: CellarDisplayMode
    /// The household's cellars, in its order.
    var cellars: [CellarSummary] = []
    /// The cellar shown; nil for all of them.
    var selectedCellarId: Binding<String?> = .constant(nil)
    @Binding var search: String
    /// What the rails of one cellar keep; it gives way to a search and comes back after it.
    var filter: Binding<CaveFilter> = .constant(.all)
    /// Every bottle of the cellar is known: the slots left are free.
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
    let events: [JournalEventList.Event]
    var cuveesHasMore = false
    var cuveesLoadMoreFailed = false
    var historyHasMore = false
    var historyLoadMoreFailed = false
    var onAction: (Action) async -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Action {
        /// A bottle's page: a card's first bottle, or one picked on a reserve's map.
        case openWine(String)
        case takeOut(String)
        case openEvent(String)
        case prefetchCuvees(after: String)
        case loadMoreCuvees
        case prefetchEvents(after: String)
        case loadMoreEvents
        case addCellar
        case openFreeSlot(SlotTarget)
        /// The empty cellar's button: the bottle scanned goes there.
        case scan(CellarSummary)
        case refresh
    }

    struct Landing: Equatable {
        /// "A2".
        let position: String
        let message: String
    }

    /// The card unfolded into a reserve's map, and which reserve.
    @State private var unfolded: (card: String, cellar: String)?

    /// How far a cellar slides to leave the screen.
    @State private var pageWidth: CGFloat = 0

    var body: some View {
        Group {
            switch displayMode {
            case .cave: cave
            case .journal:
                JournalEventList(
                    events: events,
                    hasMore: historyHasMore,
                    loadMoreFailed: historyLoadMoreFailed,
                    onEventTapped: { id in Task { await onAction(.openEvent(id)) } },
                    onPrefetch: { id in Task { await onAction(.prefetchEvents(after: id)) } },
                    onLoadMore: { await onAction(.loadMoreEvents) }
                )
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cave", systemImage: CellarDisplayMode.cave.icon) {
                            displayMode = .cave
                        }
                        .accessibilityIdentifier("cellar-mode-Cave")
                    }
                }
            }
        }
        .navigationTitle(title)
        // A large title takes the scroll view's refresh control into its bar: with the bar
        // hidden, the cave pulled without a spinner and snapped shut in one frame.
        .navigationBarTitleDisplayMode(displayMode == .cave ? .inline : .large)
        // The cave draws its own title above the cellar strip; the journal keeps
        // the bar and its way back.
        .toolbarVisibility(displayMode == .cave ? .hidden : .automatic, for: .navigationBar)
        .pullToRefresh { await onAction(.refresh) }
    }

    /// "Caves" across them all, the cellar's name once one is chosen or the household
    /// has one; the journal spans them all.
    private var title: String {
        guard displayMode == .cave else { return displayMode.title }
        if cellars.count == 1 { return cellars[0].displayName }
        return cellars.first { $0.id == selectedCellarId.wrappedValue }?.displayName ?? displayMode.title
    }

    private var singleCellar: Bool {
        cellars.count == 1 || selectedCellarId.wrappedValue != nil
    }

    private var activeCellar: CellarSummary? {
        if cellars.count == 1 { return cellars[0] }
        guard let id = selectedCellarId.wrappedValue else { return nil }
        return cellars.first { $0.id == id }
    }

    /// The cellar on screen keeps no slots: no filter, no row, no free slot.
    private var isOpenCellar: Bool { activeCellar?.isOpen == true }

    private var isSearching: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Cave

    private var resolvedRails: Rails {
        rails ?? Rails.build(
            cards: cards,
            cellars: cellars,
            selectedCellarId: selectedCellarId.wrappedValue,
            filter: filter.wrappedValue,
            knowsFreeSlots: knowsFreeSlots
        )
    }

    private var cave: some View {
        let activeRails = resolvedRails
        return ScrollViewReader { page in
            caveScroll(activeRails)
                .onChange(of: landed) { _, landed in
                    guard let landed, let rail = activeRails.rows.first(where: { $0.holds(landed.position) }) else { return }
                    withAnimation(.smooth) { page.scrollTo(rail.id, anchor: .center) }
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
                CellarStrip(cellars: cellars, selection: selectedCellarId) {
                    Task { await onAction(.addCellar) }
                }
                .padding(.bottom, 7)
                CaveSearchField(
                    prompt: isOpenCellar ? "Vin, domaine" : singleCellar ? "Vin, domaine ou place (A1)" : "Vin, domaine, cave",
                    text: $search
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 17)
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
        }
        .scrollDismissesKeyboard(.immediately)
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
        } else if cards.isEmpty, isSearching || filter.wrappedValue != .free || !knowsFreeSlots {
            empty
                .padding(.horizontal, 20)
        } else if isSearching {
            searchGridRows
        } else if isOpenCellar {
            kindRailRows(activeRails.kinds)
        } else if singleCellar {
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

    @ViewBuilder
    private var searchGridRows: some View {
        ForEach(rows, id: \.id) { row in
            Group {
                switch row {
                case let .pair(first, second):
                    HStack(alignment: .top, spacing: 13) {
                        card(first)
                        if let second { card(second) } else { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                    }
                case let .unfolded(item, reserve):
                    CaveReserveMap(
                        item: item, reserve: reserve,
                        onFold: { withAnimation(.snappy) { unfolded = nil } },
                        onOpen: { id in Task { await onAction(.openWine(id)) } }
                    )
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 13)
        }
    }

    @ViewBuilder
    private func singleCellarRailRows(_ rails: [RowRail]) -> some View {
        let spacing: CGFloat = rails.contains(where: \.twoLines) ? 22 : 19
        Color.clear.frame(height: 10)
        if rails.isEmpty { filteredOut }
        ForEach(rails) { rail in
            ZStack(alignment: .topLeading) {
                horizontalRail(rail.entries, rowId: rail.id, twoLines: rail.twoLines, leadingMargin: 14)
                if !rail.label.isEmpty {
                    CaveRowTab(label: rail.label)
                        .offset(y: -10)
                }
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
            VStack(alignment: .leading, spacing: 9) {
                Text(verbatim: rail.label)
                    .font(.title3.bold())
                    .tracking(-0.4)
                    .padding(.horizontal, 20)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("cave-kind-\(rail.id)")
                horizontalRail(rail.entries, rowId: rail.id, twoLines: rail.twoLines, leadingMargin: 20)
            }
            .padding(.bottom, 20)
        }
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

                horizontalRail(section.entries, rowId: section.id, twoLines: section.twoLines, leadingMargin: 20)
            }
            .padding(.bottom, 20)
        }
    }

    @ViewBuilder
    private func horizontalRail(
        _ entries: [RailEntry], rowId: String, twoLines: Bool, leadingMargin: CGFloat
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
                    railCards(entries, rowId: rowId)
                }
            } else {
                LazyHStack(spacing: 10) {
                    railCards(entries, rowId: rowId)
                }
            }
        }
        .modifier(LandingScroll(entryId: landed.flatMap { landed in entries.first { $0.holds(landed.position) }?.id }))
        .contentMargins(.leading, leadingMargin, for: .scrollContent)
        .contentMargins(.trailing, 20, for: .scrollContent)
        .scrollClipDisabled()
    }

    private func railCards(_ entries: [RailEntry], rowId: String) -> some View {
        ForEach(entries) { entry in
            Group {
                switch entry.content {
                case let .wine(item, bottleId):
                    CaveRailCard(
                        item: item,
                        bottleId: bottleId,
                        positions: entry.positions,
                        count: entry.count,
                        rowId: rowId,
                        onOpen: { id in Task { await onAction(.openWine(id)) } },
                        onTakeOut: { Task { await onAction(.takeOut(bottleId)) } }
                    )
                    .onAppear {
                        if cuveesHasMore { Task { await onAction(.prefetchCuvees(after: item.id)) } }
                    }
                case let .free(target):
                    CaveFreeSlotCard(
                        tag: entry.positions.first ?? "",
                        spokenPosition: entry.slots.count > 1 ? entry.positions.first ?? "" : target.label,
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

    private func card(_ item: CaveCuveeCard.Item) -> some View {
        CaveCuveeCard(
            item: item,
            onOpen: { id in Task { await onAction(.openWine(id)) } },
            onUnfold: { cellar in withAnimation(.snappy) { unfolded = (item.id, cellar) } },
            onTakeOut: { Task { await onAction(.takeOut(item.wineId)) } }
        )
        .frame(maxWidth: .infinity)
        .onAppear {
            if cuveesHasMore { Task { await onAction(.prefetchCuvees(after: item.id)) } }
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
            if singleCellar, !isOpenCellar { scopeOrFilter }
        }
        .padding(.top, 6)
    }

    /// The filter, or while a search runs the scope it covers: in the same place, so the
    /// filter reads as put aside, and it comes back as it was.
    private var scopeOrFilter: some View {
        ZStack(alignment: .trailing) {
            if isSearching {
                Text("Toute la cave")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .transition(.opacity)
                    .accessibilityIdentifier("cave-search-scope")
            } else {
                filterMenu
                    .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .trailing)))
            }
        }
        .frame(minHeight: 44)
        .fixedSize()
        .animation(.easeOut(duration: 0.2), value: isSearching)
    }

    private var filterMenu: some View {
        let current = filter.wrappedValue
        return Menu {
            Picker("Afficher", selection: filter.animation(.smooth)) {
                ForEach(CaveFilter.allCases) { Text(verbatim: $0.label).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 17, weight: .medium))
                if current != .all {
                    Text(verbatim: current.label)
                        .font(.subheadline.weight(.medium))
                }
            }
            .foregroundStyle(current == .all ? AnyShapeStyle(.primary) : AnyShapeStyle(.tint))
            .padding(.horizontal, current == .all ? 0 : 14)
            .frame(minWidth: 44, minHeight: 44)
            .background(Color(.secondarySystemFill), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Filtrer"))
        .accessibilityValue(Text(verbatim: current.label))
        .accessibilityIdentifier("cave-filter")
    }

    @ViewBuilder
    private var empty: some View {
        if search.isEmpty, let activeCellar {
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
        } else if search.isEmpty {
            ContentUnavailableView("Cave vide", systemImage: "cabinet.fill", description: Text("Ajoutez des bouteilles via le scanner"))
                .padding(.top, 60)
        } else {
            ContentUnavailableView.search(text: search)
                .padding(.top, 40)
        }
    }

    /// The cellar holds wines, none of them under the filter.
    private var filteredOut: some View {
        Group {
            switch filter.wrappedValue {
            case .free where !knowsFreeSlots:
                ProgressView()
            case .free:
                ContentUnavailableView("Aucun emplacement libre", systemImage: "cabinet.fill")
            case .ready:
                ContentUnavailableView("Aucune bouteille à boire pour le moment", systemImage: "wineglass")
            case .all, .occupied:
                ContentUnavailableView("Cave vide", systemImage: "cabinet.fill")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    // MARK: - Rails

    struct Rails: Equatable {
        let rows: [RowRail]
        let kinds: [RowRail]
        let cellars: [CellarRail]

        static let empty = Rails(rows: [], kinds: [], cellars: [])

        /// Up to this many rails, a page stacks two lines on each so it is not left half empty.
        private static let fewRails = 3

        static func build(
            cards: [CaveCuveeCard.Item],
            cellars: [CellarSummary],
            selectedCellarId: String?,
            filter: CaveFilter,
            knowsFreeSlots: Bool
        ) -> Rails {
            let activeCellar: CellarSummary? = if cellars.count == 1 {
                cellars[0]
            } else if let id = selectedCellarId {
                cellars.first { $0.id == id }
            } else {
                nil
            }
            if activeCellar?.isOpen == true {
                return Rails(
                    rows: [],
                    kinds: buildKindRails(cards: cards, activeCellar: activeCellar),
                    cellars: []
                )
            } else if cellars.count == 1 || selectedCellarId != nil {
                return Rails(
                    rows: buildRowRails(
                        cards: cards, activeCellar: activeCellar, filter: filter, knowsFreeSlots: knowsFreeSlots
                    ),
                    kinds: [],
                    cellars: []
                )
            } else {
                return Rails(
                    rows: [],
                    kinds: [],
                    cellars: buildCellarRails(cards: cards, cellars: cellars)
                )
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
            cards: [CaveCuveeCard.Item], activeCellar: CellarSummary?, filter: CaveFilter, knowsFreeSlots: Bool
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
            if knowsFreeSlots, let cellar = activeCellar, filter == .all || filter == .free {
                for slot in freeSlots(of: cellar, cards: cards) {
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
            for item in cards where filter != .free && (filter != .ready || item.isReadyToDrink) {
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

            let rails: [RowRail] = buckets.keys.sorted().compactMap { key in
                guard let bucket = buckets[key] else { return nil }
                let wines: [RailEntry] = bucket.byItem.values.compactMap { item, slots in
                    let ordered = slots.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
                    guard let first = ordered.first else { return nil }
                    let stockSlots = ordered.map {
                        CellarStock.Slot(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
                    }
                    let positions = isReserve
                        ? CellarStock.runGroups(stockSlots).map(CellarStock.runLabel)
                        : CellarStock.columnRuns(stockSlots)
                    return RailEntry(
                        id: "\(key)-\(item.id)", content: .wine(item, bottleId: first.beverageId),
                        slots: stockSlots, positions: positions
                    )
                }
                let entries = (wines + freeEntries(free[key] ?? [], in: activeCellar, isReserve: isReserve))
                    .sorted(by: RailEntry.inOrder)
                guard !entries.isEmpty else { return nil }
                return RowRail(
                    id: bucket.label, label: bucket.label, entries: entries,
                    twoLines: (isWide || isReserve) && entries.count > 2
                )
            }
            // Bottles whose cellar without slots is gone: in this one, on no row.
            guard filter != .free else { return rails }
            let loose = cards
                .filter { filter != .ready || $0.isReadyToDrink }
                .compactMap { item in
                    CellarPage.slotlessEntry(item, item.slots.filter { targetId == nil || $0.cellarId == targetId }, prefix: "row")
                }
                .sorted(by: RailEntry.inOrder)
            guard !loose.isEmpty else { return rails }
            return rails + [RowRail(id: "loose", label: "", entries: loose, twoLines: false)]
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
                guard let pairs = byCellar[cellar.id], !pairs.isEmpty else { return nil }
                let loose = pairs.compactMap { CellarPage.slotlessEntry($0.item, $0.slots, prefix: cellar.id) }
                let placed: [RailEntry] = pairs.compactMap { item, slots in
                    let ordered = slots.filter(\.hasSlot).sorted { ($0.row, $0.col) < ($1.row, $1.col) }
                    guard let first = ordered.first else { return nil }
                    let stockSlots = ordered.map {
                        CellarStock.Slot(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
                    }
                    let positions = CellarStock.runGroups(stockSlots).map(CellarStock.runLabel)
                    return RailEntry(
                        id: "\(cellar.id)-\(item.id)", content: .wine(item, bottleId: first.beverageId),
                        slots: stockSlots, positions: positions
                    )
                }
                let entries = placed.sorted(by: RailEntry.inOrder) + loose.sorted(by: RailEntry.inOrder)
                let isLarge = cellar.rows > CellarStock.reserveSide || cellar.cols > CellarStock.reserveSide
                return CellarRail(cellar: cellar, entries: entries, twoLines: (isFew || isLarge) && entries.count > 2)
            }
        }

        /// The cellar's slots no bottle fills, in its physical order.
        private static func freeSlots(of cellar: CellarSummary, cards: [CaveCuveeCard.Item]) -> [CellarStock.Slot] {
            var filled = Set<Int>()
            for card in cards {
                for slot in card.slots where slot.cellarId == cellar.id && slot.hasSlot {
                    filled.insert(slot.row * 1000 + slot.col)
                }
            }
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

        /// One card per free slot; a reserve, with its thousands, gathers neighbours in a run.
        private static func freeEntries(
            _ slots: [CellarStock.Slot], in cellar: CellarSummary?, isReserve: Bool
        ) -> [RailEntry] {
            guard let cellar, !slots.isEmpty else { return [] }
            let groups = isReserve ? CellarStock.runGroups(slots) : slots.map { [$0] }
            return groups.map { group in
                let first = group[0]
                return RailEntry(
                    id: "free-\(first.rowLabel)\(first.colLabel)",
                    content: .free(SlotTarget(
                        cellarId: cellar.id, cellarName: cellar.displayName,
                        rowLabel: first.rowLabel, colLabel: first.colLabel
                    )),
                    slots: group,
                    positions: isReserve ? [CellarStock.runLabel(group)] : CellarStock.columnRuns(group)
                )
            }
        }
    }

    struct RailEntry: Identifiable, Equatable {
        let id: String
        let content: Content
        let slots: [CellarStock.Slot]
        let positions: [String]
        /// How many bottles without a slot the card stands for; their `slots` only order them.
        var count: Int? = nil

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
        var id: String { cellar.id }
    }

    /// A wine's bottles standing without a slot, as one card with their count.
    private static func slotlessEntry(_ item: CaveCuveeCard.Item, _ slots: [CuveeSlot], prefix: String) -> RailEntry? {
        let ordered = slots.filter { !$0.hasSlot }.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
        guard let first = ordered.first else { return nil }
        return RailEntry(
            id: "\(prefix)-loose-\(item.id)", content: .wine(item, bottleId: first.beverageId),
            slots: ordered.map { .init(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) },
            positions: [], count: ordered.count
        )
    }

    private static func blockLabel(startRow: Int, totalRows: Int) -> String {
        let endRow = min(startRow + 4, max(startRow, totalRows - 1))
        let name: (Int) -> String = { row in
            row < 26 ? String(UnicodeScalar(UInt8(65 + row))) : "\(row + 1)"
        }
        return startRow == endRow ? name(startRow) : "\(name(startRow))–\(name(endRow))"
    }

    // MARK: - Search grid rows

    private enum Row {
        case pair(CaveCuveeCard.Item, CaveCuveeCard.Item?)
        case unfolded(CaveCuveeCard.Item, CaveReserveMap.Reserve)

        var id: String {
            switch self {
            case let .pair(first, second): "\(first.id)|\(second?.id ?? "")"
            case let .unfolded(item, _): "unfolded-\(item.id)"
            }
        }
    }

    /// The cards two by two; the unfolded one takes a row of its own.
    private var rows: [Row] {
        var result: [Row] = []
        var pending: CaveCuveeCard.Item?
        for item in cards {
            if let unfolded, unfolded.card == item.id, let reserve = item.reserves[unfolded.cellar] {
                if let first = pending { result.append(.pair(first, nil)); pending = nil }
                result.append(.unfolded(item, reserve))
            } else if let first = pending {
                result.append(.pair(first, item))
                pending = nil
            } else {
                pending = item
            }
        }
        if let first = pending { result.append(.pair(first, nil)) }
        return result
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
    @Previewable @State var mode: CellarDisplayMode = .cave
    @Previewable @State var search = ""
    NavigationStack {
        CellarPage(
            displayMode: $mode, cellars: CellarSummary.previews, search: $search,
            cards: CaveCuveeCard.Item.previews, events: []
        )
    }
}

#Preview("Une cave") {
    @Previewable @State var mode: CellarDisplayMode = .cave
    @Previewable @State var search = ""
    @Previewable @State var selected: String? = "bas"
    @Previewable @State var filter = CaveFilter.all
    NavigationStack {
        CellarPage(
            displayMode: $mode, cellars: CellarSummary.previews, selectedCellarId: $selected, search: $search,
            filter: $filter, knowsFreeSlots: true,
            cards: CellarCuvee.previews.map { cuvee in
                CaveCuveeCard.Item(
                    cuvee: CellarCuvee(key: cuvee.key, wine: cuvee.wine, slots: cuvee.slots.filter { $0.cellarId == "bas" }),
                    cellars: CellarSummary.previews
                )
            }.filter { $0.count > 0 },
            events: []
        )
    }
}

#Preview("Sans emplacement") {
    @Previewable @State var mode: CellarDisplayMode = .cave
    @Previewable @State var search = ""
    @Previewable @State var selected: String? = CellarSummary.cupboard.id
    NavigationStack {
        CellarPage(
            displayMode: $mode, cellars: CellarSummary.withCupboard, selectedCellarId: $selected, search: $search,
            knowsFreeSlots: true, cards: CaveCuveeCard.Item.cupboard, events: []
        )
    }
}

#Preview("Sans emplacement, vins par couleur") {
    @Previewable @State var mode: CellarDisplayMode = .cave
    @Previewable @State var search = ""
    @Previewable @State var selected: String? = CellarSummary.cupboard.id
    NavigationStack {
        CellarPage(
            displayMode: $mode, cellars: CellarSummary.withCupboard, selectedCellarId: $selected, search: $search,
            knowsFreeSlots: true, cards: CaveCuveeCard.Item.wineCupboard, events: []
        )
    }
}

#Preview("Cave vide") {
    @Previewable @State var mode: CellarDisplayMode = .cave
    @Previewable @State var search = ""
    NavigationStack {
        CellarPage(displayMode: $mode, search: $search, cards: [], events: [])
    }
}
