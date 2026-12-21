import SwiftUI

/// The cave: browsed without a search, wines line up on horizontal rails by row (or
/// by cellar across every cellar), with a left-edge row tab perched above each rail.
/// Typing a search switches to the two-column grid with mini-plans and unfoldable
/// reserve maps; the clock opens the journal.
struct CellarPage: View {
    @Binding var displayMode: CellarDisplayMode
    /// The household's cellars, in its order.
    var cellars: [CellarSummary] = []
    /// The cellar shown; nil for all of them.
    var selectedCellarId: Binding<String?> = .constant(nil)
    @Binding var search: String
    let cards: [CaveCuveeCard.Item]
    let events: [JournalEventList.Event]
    var cuveesHasMore = false
    var cuveesLoadMoreFailed = false
    var historyHasMore = false
    var historyLoadMoreFailed = false
    var onAction: (Action) async -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var typeSize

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
        case refresh
    }

    /// The card unfolded into a reserve's map, and which reserve.
    @State private var unfolded: (card: String, cellar: String)?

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
        .navigationBarTitleDisplayMode(.large)
        // The cave draws its own title, the cellar menu under it; the journal keeps
        // the bar and its way back.
        .toolbarVisibility(displayMode == .cave ? .hidden : .automatic, for: .navigationBar)
        .refreshable { await onAction(.refresh) }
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

    private var isSearching: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Cave

    private var cave: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 13) {
                header
                    .padding(.horizontal, 20)
                searchRow
                    .padding(.horizontal, 20)
                    .padding(.bottom, 4)
                if cards.isEmpty {
                    empty
                        .padding(.horizontal, 20)
                } else if isSearching {
                    searchGrid
                        .padding(.horizontal, 20)
                } else if singleCellar {
                    singleCellarRails
                } else {
                    allCellarsRails
                }
                if cuveesHasMore && !cuveesLoadMoreFailed && !cards.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .accessibilityLabel(Text("Chargement de plus de vins"))
                        .task { await onAction(.loadMoreCuvees) }
                }
            }
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private var searchGrid: some View {
        LazyVStack(alignment: .leading, spacing: 13) {
            ForEach(rows, id: \.id) { row in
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
        }
    }

    private var singleCellarRails: some View {
        let rails = rowRails
        let hasTwoLines = rails.contains(where: \.twoLines)
        return VStack(alignment: .leading, spacing: hasTwoLines ? 22 : 19) {
            ForEach(rails) { rail in
                ZStack(alignment: .topLeading) {
                    horizontalRail(rail.entries, rowId: rail.id, twoLines: rail.twoLines, leadingMargin: 14)
                    CaveRowTab(label: rail.label)
                        .offset(y: -10)
                }
                .accessibilityIdentifier("cave-row-\(rail.id)")
            }
        }
        .padding(.top, 10)
    }

    private var allCellarsRails: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(cellarRails) { section in
                VStack(alignment: .leading, spacing: 9) {
                    Button {
                        withAnimation(.snappy) { selectedCellarId.wrappedValue = section.cellar.id }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(verbatim: section.cellar.displayName)
                                .font(.title3.bold())
                                .tracking(-0.4)
                                .foregroundStyle(.primary)
                            (section.bottleCount == 1
                                ? Text("1 bouteille")
                                : Text("\(section.bottleCount) bouteilles"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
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
            }
        }
        .padding(.top, 2)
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
        .contentMargins(.leading, leadingMargin, for: .scrollContent)
        .contentMargins(.trailing, 20, for: .scrollContent)
        .scrollClipDisabled()
    }

    private func railCards(_ entries: [RailEntry], rowId: String) -> some View {
        ForEach(entries) { entry in
            CaveRailCard(
                item: entry.item,
                bottleId: entry.bottleId,
                positions: entry.positions,
                rowId: rowId,
                onOpen: { id in Task { await onAction(.openWine(id)) } },
                onTakeOut: { Task { await onAction(.takeOut(entry.bottleId)) } }
            )
            .onAppear { Task { await onAction(.prefetchCuvees(after: entry.item.id)) } }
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
        .onAppear { Task { await onAction(.prefetchCuvees(after: item.id)) } }
    }

    /// The title, and the menu of cellars it opens: every cellar, each one, and a
    /// cellar to add.
    private var header: some View {
        Menu {
            Picker("Cave", selection: selectedCellarId) {
                if cellars.count > 1 {
                    Label("Caves", systemImage: "square.stack.3d.up").tag(String?.none)
                }
                ForEach(cellars) { cellar in
                    Label(cellar.displayName, systemImage: CellarDisplayMode.cave.icon)
                        .tag(cellars.count > 1 ? String?.some(cellar.id) : String?.none)
                }
            }
            Divider()
            Button("Ajouter une cave", systemImage: "plus") {
                Task { await onAction(.addCellar) }
            }
            .accessibilityIdentifier("cellar-picker-add")
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityAddTraits(.isHeader)
        .accessibilityHint(Text("Changer de cave"))
        .accessibilityIdentifier("cellar-picker")
        .padding(.top, 6)
    }

    private var searchRow: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField(
                    singleCellar ? "Vin, domaine, appellation" : "Vin, domaine, cave",
                    text: $search
                )
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("cave-search")
                if !search.isEmpty {
                    Button("Effacer", systemImage: "xmark.circle.fill") { search = "" }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 13)
            .frame(minHeight: 44)
            .background(Color(.secondarySystemFill), in: .capsule)
            Button {
                displayMode = .journal
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .background(Color(.secondarySystemFill), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Journal"))
            .accessibilityIdentifier("cellar-mode-Journal")
        }
    }

    @ViewBuilder
    private var empty: some View {
        if search.isEmpty {
            ContentUnavailableView("Cave vide", systemImage: "cabinet.fill", description: Text("Ajoutez des bouteilles via le scanner"))
                .padding(.top, 60)
        } else {
            ContentUnavailableView.search(text: search)
                .padding(.top, 40)
        }
    }

    // MARK: - Rails

    private struct RailEntry: Identifiable {
        let id: String
        let item: CaveCuveeCard.Item
        let bottleId: String
        let positions: [String]
        let sortRow: Int
        let sortCol: Int
    }

    private struct RowRail: Identifiable {
        let id: String
        let label: String
        let entries: [RailEntry]
        let twoLines: Bool
    }

    private struct CellarRail: Identifiable {
        let cellar: CellarSummary
        let bottleCount: Int
        let entries: [RailEntry]
        var id: String { cellar.id }
        var twoLines: Bool {
            entries.count > 2 && (cellar.rows > CellarStock.reserveSide || cellar.cols > CellarStock.reserveSide)
        }
    }

    /// One cellar's rails: one rail per row for small and wide cellars (column-only
    /// tags), or blocks of five rows for a large reserve (full position tags). Small
    /// cellars (few columns) stay on a single line per row; wide cellars (> 12 columns)
    /// stack two lines per rail whenever a rail holds more than two cuvées.
    private var rowRails: [RowRail] {
        let targetId = activeCellar?.id
        let isWide = (activeCellar?.cols ?? 0) > CellarStock.reserveSide
        let isReserve = (activeCellar?.rows ?? 0) > CellarStock.reserveSide
        let blockSize = 5

        struct Bucket {
            var label: String
            var byItem: [String: (item: CaveCuveeCard.Item, slots: [CuveeSlot])] = [:]
        }

        var buckets: [Int: Bucket] = [:]
        for item in cards {
            let matching = targetId.map { id in item.slots.filter { $0.cellarId == id } } ?? item.slots
            for slot in matching {
                let key = isReserve ? slot.row / blockSize : slot.row
                let label: String = if isReserve {
                    Self.blockLabel(startRow: key * blockSize, totalRows: activeCellar?.rows ?? (key * blockSize + blockSize))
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
            let entries: [RailEntry] = bucket.byItem.values.compactMap { item, slots in
                let ordered = slots.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
                guard let first = ordered.first else { return nil }
                let stockSlots = ordered.map {
                    CellarStock.Slot(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
                }
                let positions = isReserve
                    ? CellarStock.runGroups(stockSlots).map(CellarStock.runLabel)
                    : CellarStock.columnRuns(stockSlots)
                return RailEntry(
                    id: "\(key)-\(item.id)", item: item, bottleId: first.beverageId,
                    positions: positions, sortRow: first.row, sortCol: first.col
                )
            }
            .sorted { ($0.sortRow, $0.sortCol, $0.item.title) < ($1.sortRow, $1.sortCol, $1.item.title) }
            guard !entries.isEmpty else { return nil }
            return RowRail(
                id: bucket.label, label: bucket.label, entries: entries,
                twoLines: (isWide || isReserve) && entries.count > 2
            )
        }
    }

    /// Every cellar as its own horizontal rail, in the household's order.
    private var cellarRails: [CellarRail] {
        var byCellar: [String: [(item: CaveCuveeCard.Item, slots: [CuveeSlot])]] = [:]
        for item in cards {
            let grouped = Dictionary(grouping: item.slots, by: \.cellarId)
            for (cellarId, slots) in grouped {
                byCellar[cellarId, default: []].append((item, slots))
            }
        }
        return cellars.compactMap { cellar in
            guard let pairs = byCellar[cellar.id], !pairs.isEmpty else { return nil }
            let entries: [RailEntry] = pairs.compactMap { item, slots in
                let ordered = slots.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
                guard let first = ordered.first else { return nil }
                let stockSlots = ordered.map {
                    CellarStock.Slot(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
                }
                let positions = CellarStock.runGroups(stockSlots).map(CellarStock.runLabel)
                return RailEntry(
                    id: "\(cellar.id)-\(item.id)", item: item, bottleId: first.beverageId,
                    positions: positions, sortRow: first.row, sortCol: first.col
                )
            }
            .sorted { ($0.sortRow, $0.sortCol, $0.item.title) < ($1.sortRow, $1.sortCol, $1.item.title) }
            let totalBottles = max(cellar.placedCount, pairs.reduce(0) { $0 + $1.slots.count })
            return CellarRail(cellar: cellar, bottleCount: totalBottles, entries: entries)
        }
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
    NavigationStack {
        CellarPage(
            displayMode: $mode, cellars: CellarSummary.previews, selectedCellarId: $selected, search: $search,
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

#Preview("Cave vide") {
    @Previewable @State var mode: CellarDisplayMode = .cave
    @Previewable @State var search = ""
    NavigationStack {
        CellarPage(displayMode: $mode, search: $search, cards: [], events: [])
    }
}
