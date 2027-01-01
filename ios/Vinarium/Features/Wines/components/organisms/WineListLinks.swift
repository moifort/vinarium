import SwiftUI

/// The three lists a page of drinks leads to.
enum WineListLink: String, CaseIterable, Identifiable {
    case all, favorites, wishes
    var id: String { rawValue }

    var filters: WineListFilters {
        switch self {
        case .all: .all
        case .favorites: .favorites
        case .wishes: .wishes
        }
    }

    func count(in figures: WinesShowcase.Figures) -> Int {
        switch self {
        case .all: figures.drinks
        case .favorites: figures.favorites
        case .wishes: figures.wishes
        }
    }

    var icon: Image {
        switch self {
        case .all: Image("tab.drinks.fill")
        case .favorites: Image(systemName: "heart.fill")
        case .wishes: Image(systemName: "bookmark.fill")
        }
    }
}

/// The lists side by side, each with what it holds.
struct WineListShortcuts: View {
    let figures: WinesShowcase.Figures
    let onOpen: (WineListFilters) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(WineListLink.allCases) { link in
                if link != .all { Divider().padding(.vertical, 14) }
                Button { onOpen(link.filters) } label: {
                    VStack(spacing: 5) {
                        link.icon
                            .font(.system(size: 21))
                            .frame(height: 25)
                            .accessibilityHidden(true)
                        VStack(spacing: 0) {
                            Text(title(of: link))
                                .font(.system(size: 14, weight: .semibold))
                            Text(link.count(in: figures), format: .number)
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .contentTransition(.numericText())
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    }
                    .padding(EdgeInsets(top: 13, leading: 4, bottom: 11, trailing: 4))
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("wines-list-\(link.rawValue)")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 20))
    }

    private func title(of link: WineListLink) -> LocalizedStringKey {
        switch link {
        case .all: "Tout"
        case .favorites: "Préférés"
        case .wishes: "Envies"
        }
    }
}

/// The lists one under the other, as long as the page has nothing else to show.
struct WineListLinks: View {
    let figures: WinesShowcase.Figures
    let onOpen: (WineListFilters) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(WineListLink.allCases) { link in
                if link != .all { Divider().padding(.leading, 54) }
                Button { onOpen(link.filters) } label: {
                    HStack(spacing: 13) {
                        link.icon
                            .font(.system(size: 19))
                            .frame(width: 26)
                            .accessibilityHidden(true)
                        Text(title(of: link)).font(.body.weight(.medium))
                        Spacer(minLength: 8)
                        Text(link.count(in: figures), format: .number)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("wines-list-\(link.rawValue)")
            }
        }
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 20))
    }

    private func title(of link: WineListLink) -> LocalizedStringKey {
        switch link {
        case .all: "Tout"
        case .favorites: "Mes préférés"
        case .wishes: "Liste d’envies"
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        WineListShortcuts(figures: WinesShowcase.preview.figures) { _ in }
        WineListShortcuts(figures: .init(drinks: 12_480, favorites: 1_320, wishes: 248)) { _ in }
        WineListLinks(figures: .init()) { _ in }
    }
    .padding(20)
}
