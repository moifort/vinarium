import SwiftUI

struct WineListPage: View {
    @Binding var filters: WineListFilters
    let groups: [WineListContent.Group]
    var hasMore = false
    var isLoading = false
    var loadFailed = false
    let onAction: (WineListContent.Action) -> Void

    @State private var width: CGFloat = 0

    private var isUnfiltered: Bool { filters.scope == .all && filters.kind == nil }
    private var showsPills: Bool { !(groups.isEmpty && isUnfiltered) }

    var body: some View {
        content
            .safeAreaBar(edge: .top, spacing: 0) {
                // Nothing to sort through before the first drink. Folded rather than left out:
                // a bar that gains its content with the first rows draws its blur over it.
                KindPills(selection: $filters.kind)
                    .frame(height: showsPills ? 44 : 0)
                    .opacity(showsPills ? 1 : 0)
                    .accessibilityHidden(!showsPills)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .navigationTitle(Text(verbatim: filters.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    // What the back button, the menu and the search leave free.
                    NaturalWidth(limit: max(120, width - 212)) {
                        Text(verbatim: filters.title)
                            .font(.system(size: 22, weight: .bold))
                            .tracking(-0.6)
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                .sharedBackgroundVisibility(.hidden)
            }
            // Before the search: a bar draws the outer modifier's buttons first.
            .toolbar {
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ToolbarItem(placement: .topBarTrailing) { menu }
                    .sharedBackgroundVisibility(.hidden)
            }
            .searchToolbarButton()
    }

    @ViewBuilder
    private var content: some View {
        if !groups.isEmpty {
            WineListContent(groups: groups, hasMore: hasMore, onAction: onAction)
        } else if isLoading {
            LoadingStateView()
        } else if loadFailed {
            // A network failure must not disguise itself as an empty list: nothing
            // shows, and a pull tries again.
            PullToRefreshSpace()
        } else {
            PullToRefreshSpace { emptyState }
        }
    }

    private var menu: some View {
        Menu {
            // Toggles: an inline picker takes its section's title away.
            Section("Afficher") {
                ForEach(WineListScope.views, id: \.self) { scope in
                    Toggle(scope.name, isOn: Binding(get: { filters.scope == scope }, set: { _ in filters.scope = scope }))
                }
            }
            Section("Trier") {
                ForEach(WineSort.allCases) { sort in
                    Toggle(sort.label, isOn: Binding(get: { filters.sort == sort }, set: { _ in filters.sort = sort }))
                }
            }
        } label: {
            Label("Trier et filtrer", systemImage: "line.3.horizontal.decrease")
                .labelStyle(.iconOnly)
        }
        .menuStyle(.button)
        .buttonStyle(FilterCircle(isFilled: filters.isMenuActive))
        .accessibilityIdentifier("winelist-sort-menu")
    }

    @ViewBuilder
    private var emptyState: some View {
        if isUnfiltered {
            ContentUnavailableView {
                Label { Text("Aucun alcool") } icon: { Image("tab.drinks.fill") }
            } description: {
                Text("Une étiquette scannée apparaît ici.")
            }
        } else {
            ContentUnavailableView {
                Label { Text("Aucun résultat") } icon: { Image("tab.drinks.fill") }
            } description: {
                Text("Aucun alcool ne correspond à ces filtres.")
            } actions: {
                Button("Effacer les filtres") { filters = .all }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .tint(.primary)
                    .accessibilityIdentifier("winelist-clear-filters")
            }
        }
    }
}

/// A bar button on its own glass, filled while a filter is on. A style of its own: a bar
/// redraws a menu in any system style as its own button, without the fill.
private struct FilterCircle: ButtonStyle {
    let isFilled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(isFilled ? Color(.systemBackground) : .primary)
            .frame(width: 44, height: 44)
            .background(isFilled ? Color(.label) : .clear, in: .circle)
            .contentShape(.circle)
            // Over glass, the fill would turn grey.
            .glassEffect(isFilled ? .identity : .regular.interactive(), in: .circle)
    }
}

/// Its content at its natural width up to a limit, whatever it is offered: a bar squeezes
/// a text that accepts to be cut down to its first letter.
private struct NaturalWidth: Layout {
    let limit: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let natural = content.sizeThatFits(.unspecified)
        return CGSize(width: min(natural.width, limit), height: natural.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

#Preview("Usual") {
    @Previewable @State var filters = WineListFilters.all
    NavigationStack { WineListPage(filters: $filters, groups: WineListContent.Group.previews) { _ in } }
}

#Preview("By rating") {
    @Previewable @State var filters = WineListFilters(sort: .rating)
    NavigationStack { WineListPage(filters: $filters, groups: WineListContent.Group.previewsByRating) { _ in } }
}

#Preview("No result") {
    @Previewable @State var filters = WineListFilters(scope: .inCellar, kind: .rose)
    NavigationStack { WineListPage(filters: $filters, groups: []) { _ in } }
}

#Preview("Empty") {
    @Previewable @State var filters = WineListFilters.all
    NavigationStack { WineListPage(filters: $filters, groups: []) { _ in } }
}
