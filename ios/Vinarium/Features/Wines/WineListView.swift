import SwiftUI

/// The full list, pushed from the wines tab's first page.
struct WineListView: View {
    @State private var viewModel: WineListViewModel
    @State private var selectedWineId: String?
    /// A task restarts each time the list reappears, on the way back from a wine's
    /// sheet too, which asks nothing unless a change was announced.
    @State private var hasLoaded = false

    init(opening: WineListFilters) {
        _viewModel = State(initialValue: WineListViewModel(opening: opening))
    }

    var body: some View {
        WineListPage(
            filters: $viewModel.filters,
            groups: viewModel.groups,
            hasMore: viewModel.hasMore && !viewModel.loadMoreFailed,
            isLoading: viewModel.isLoading,
            loadFailed: viewModel.loadFailed,
            onAction: perform
        )
        .pullToRefresh { await viewModel.refresh() }
        // Over the cached wines when the disk had them. A change of filters goes through
        // the ViewModel.
        .task {
            guard !hasLoaded else { return }
            hasLoaded = true
            await viewModel.load()
            // Left before the answer (a sheet pushed at once): ask again next time.
            if Task.isCancelled { hasLoaded = false }
        }
        // Reloaded in place: the rows stay and move to their new spot instead of the list
        // emptying behind a loader.
        .onReceive(NotificationCenter.default.publisher(for: .vinariumDataDidChange)) { _ in viewModel.reloadInPlace() }
        .onReceive(NotificationCenter.default.publisher(for: .vinariumDataDidReload)) { _ in viewModel.reloadInPlace() }
        .pushesDetail(item: Binding(
            get: { selectedWineId.map { WineIdWrapper(id: $0) } },
            set: { selectedWineId = $0?.id }
        )) { wrapper in
            WineDetailView(
                wineId: wrapper.id,
                preview: viewModel.wines.first { $0.id == wrapper.id }.map(WineSheetPreview.init(wine:))
            )
        }
    }

    private func perform(_ action: WineListContent.Action) {
        switch action {
        case let .open(id):
            WineDetailCache.shared.prefetch(id: id)
            selectedWineId = id
        case let .reached(id):
            viewModel.prefetchIfNeeded(for: id)
        case .loadMore:
            Task { await viewModel.loadMore() }
        }
    }
}

#Preview("Wine list") {
    NavigationStack { WineListView(opening: .all) }
}
