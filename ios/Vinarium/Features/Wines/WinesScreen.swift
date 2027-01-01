import SwiftUI

/// The last tab: a first page of tiles and shelves, and the full list behind it.
struct WinesScreen: View {
    /// A list to open at once, asked by the home or by a scan.
    @Binding var listOpening: WineListFilters?
    /// Bumped after joining a household, whose shared wines then appear.
    var refreshTrigger: UUID = UUID()

    @State private var viewModel = WinesViewModel()
    @State private var opened: Opened?
    @State private var loadedTrigger: UUID?
    @State private var isOnScreen = false
    /// A mutation landed while the page was out of sight.
    @State private var needsReload = false

    var body: some View {
        NavigationStack {
            WinesPage(
                showcase: viewModel.showcase,
                portraits: viewModel.portraits,
                loadFailed: viewModel.loadFailed,
                onAction: perform
            )
            .pullToRefresh { await viewModel.load() }
            .task(id: refreshTrigger) {
                guard loadedTrigger != refreshTrigger else { return }
                loadedTrigger = refreshTrigger
                await viewModel.load()
                if Task.isCancelled { loadedTrigger = nil }
            }
            .onAppear {
                isOnScreen = true
                if needsReload { reload() }
            }
            .onDisappear { isOnScreen = false }
            .onReceive(NotificationCenter.default.publisher(for: .vinariumDataDidChange)) { _ in dataChanged() }
            .onReceive(NotificationCenter.default.publisher(for: .vinariumDataDidReload)) { _ in dataChanged() }
            .pushesDetail(item: $opened) { opened in
                destination(opened).id(opened.id)
            }
            // A home shortcut may be the first time this tab is mounted.
            .onChange(of: listOpening, initial: true) {
                guard let asked = listOpening else { return }
                opened = Opened(target: .list(asked))
                listOpening = nil
            }
        }
    }

    private struct Opened: Identifiable {
        enum Target {
            case list(WineListFilters)
            case wine(WinesShowcase.Bottle)
        }

        let id = UUID()
        let target: Target
    }

    @ViewBuilder
    private func destination(_ opened: Opened) -> some View {
        switch opened.target {
        case let .list(filters): WineListView(opening: filters)
        case let .wine(bottle): WineDetailView(wineId: bottle.id, preview: WineSheetPreview(bottle: bottle))
        }
    }

    private func perform(_ action: WinesPage.Action) {
        switch action {
        case let .openList(filters):
            opened = Opened(target: .list(filters))
        case let .openWine(bottle):
            WineDetailCache.shared.prefetch(id: bottle.id)
            opened = Opened(target: .wine(bottle))
        }
    }

    private func dataChanged() {
        if isOnScreen { reload() } else { needsReload = true }
    }

    private func reload() {
        needsReload = false
        Task { await viewModel.reload() }
    }
}
