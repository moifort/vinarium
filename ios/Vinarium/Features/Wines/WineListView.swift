import SwiftUI

/// The full list, pushed from the wines tab's first page.
struct WineListView: View {
    @State private var viewModel: WineListViewModel
    @State private var selectedWineId: String?
    /// A task restarts each time the list reappears, on the way back from a wine's
    /// sheet too, which asks nothing unless the sheet changed something (`onRemoved`,
    /// `onUpdated`).
    @State private var hasLoaded = false

    init(opening: WineListOpening) {
        _viewModel = State(initialValue: WineListViewModel(opening: opening))
    }

    var body: some View {
        // Always render the page (the pinned view/filter bar at the top); only the
        // list body switches to a loader on a view/sort/filter change.
        WineListPage(
            mode: $viewModel.mode,
            sort: $viewModel.sort,
            sortDescending: $viewModel.sortDescending,
            statusFilter: $viewModel.statusFilter,
            colorFilter: $viewModel.colorFilter,
            beverageTypeFilter: $viewModel.beverageTypeFilter,
            groups: viewModel.mappedGroups,
            hasMore: viewModel.hasMore,
            isLoading: viewModel.isLoading,
            loadMoreFailed: viewModel.loadMoreFailed,
            loadFailed: viewModel.error != nil,
            onWineTapped: {
                WineDetailCache.shared.prefetch(id: $0)
                selectedWineId = $0
            },
            onRefresh: { await viewModel.refresh() },
            onPrefetch: { viewModel.prefetchIfNeeded(for: $0) },
            onLoadMore: { await viewModel.loadMore() }
        )
        // Over the cached wines when the disk had them. View, sort and filter changes go
        // through the ViewModel's didSet hooks (scheduleReload).
        .task {
            guard !hasLoaded else { return }
            hasLoaded = true
            await viewModel.load()
            // Left before the answer (a sheet pushed at once): ask again next time.
            if Task.isCancelled { hasLoaded = false }
        }
        .pushesDetail(item: Binding(
            get: { selectedWineId.map { WineIdWrapper(id: $0) } },
            set: { selectedWineId = $0?.id }
        )) { wrapper in
            WineDetailView(
                wineId: wrapper.id,
                preview: viewModel.wines.first { $0.id == wrapper.id }.map(WineSheetPreview.init(wine:)),
                // Reloaded in place: the rows stay and move to their new spot
                // instead of the list emptying behind a loader.
                onRemoved: { viewModel.reloadInPlace() },
                onUpdated: { viewModel.reloadInPlace() }
            )
        }
    }
}

#Preview("Wine list") {
    NavigationStack { WineListView(opening: .all) }
}
