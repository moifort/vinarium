#if DEBUG
import SwiftUI

/// The list over the mockup's drinks, pushed from a page as in the app, its menu and its
/// pills alive.
struct DebugWineList: View {
    @State private var path: [WineListFilters]
    private let wines: [Wine]

    init(opening: WineListFilters = .all, wines: [Wine] = Wine.listPreviews) {
        _path = State(initialValue: [opening])
        self.wines = wines
    }

    var body: some View {
        NavigationStack(path: $path) {
            WinesPage(showcase: .preview) { action in
                if case let .openList(filters) = action { path.append(filters) }
            }
            .navigationDestination(for: WineListFilters.self) { DebugWineListPage(opening: $0, wines: wines) }
        }
        .environment(SearchPresenter())
    }
}

private struct DebugWineListPage: View {
    @State private var viewModel: WineListViewModel

    init(opening: WineListFilters, wines: [Wine]) {
        let client = WineListClient(
            page: { kind, sort, _, _ in
                let items = sort.sorted(wines.filter { kind == nil || WinesShowcase.Kind($0) == kind })
                return WinePage(items: items, hasMore: false)
            },
            whole: { scope in
                wines.filter {
                    switch scope {
                    case .inCellar: $0.isInCellar
                    case .tasted: $0.consumedDate != nil || $0.rating != nil
                    case .favorites: $0.isFavorite
                    case .wishes: $0.isRecommended
                    case let .domain(name): $0.domain == name
                    case .all, .gifts, .card: true
                    }
                }
            }
        )
        _viewModel = State(initialValue: WineListViewModel(opening: opening, client: client, keepsSnapshots: false))
    }

    var body: some View {
        WineListPage(filters: $viewModel.filters, groups: viewModel.groups, isLoading: viewModel.isLoading) { _ in }
            .pullToRefresh { await viewModel.refresh() }
            .task { await viewModel.load() }
    }
}

#Preview {
    DebugWineList()
}
#endif
