import SwiftUI

/// The cave: every wine of the household's cellars as a card, or one cellar's, chosen
/// in the title's menu; a search over them; and the journal behind the clock. A large
/// reserve's line on a card unfolds the card across the grid into the reserve's map.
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

    // MARK: - Cave

    private var cave: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 13) {
                header
                searchRow
                    .padding(.bottom, 4)
                if cards.isEmpty {
                    empty
                } else {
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
                    if cuveesHasMore && !cuveesLoadMoreFailed {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .accessibilityLabel(Text("Chargement de plus de vins"))
                            .task { await onAction(.loadMoreCuvees) }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func card(_ item: CaveCuveeCard.Item) -> some View {
        CaveCuveeCard(
            item: item,
            singleCellar: singleCellar,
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

    // MARK: - Rows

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
