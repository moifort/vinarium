import SwiftUI

/// The four figures under the title, set in a line with short hairlines between them:
/// the bottles in the cellar, those ready to drink, the favorites and what the cellar
/// is worth, over the sky of the wines' painting. Each one opens what it counts.
struct HomeFigures: View {
    let figures: Figures
    var onTapped: (Figure) -> Void

    enum Figure { case bottles, ready, favorites, value }

    var body: some View {
        HStack(spacing: 0) {
            cell(.bottles, value: "\(figures.bottleCount)", label: "En cave", identifier: "stat-bottles")
            divider
            cell(.ready, value: "\(figures.readyCount)", label: "À boire", identifier: "stat-ready")
            divider
            cell(.favorites, value: "\(figures.favoriteCount)", label: "Favoris", identifier: "stat-favorites")
            divider
            cell(
                .value,
                value: Money.formattedFromEur(figures.totalValue, fractionLength: 0),
                label: "Valeur",
                identifier: "stat-value"
            )
        }
        .padding(.horizontal, 14)
    }

    /// Over the painting's sky: a deep ink by day, white at dusk.
    @Environment(\.colorScheme) private var colorScheme
    private var ink: Color { colorScheme == .dark ? .white : Color(hex: 0x172A3D) }
    private var sub: Color { colorScheme == .dark ? Color(hex: 0xF4F7FF).opacity(0.87) : Color(hex: 0x445569) }

    private var divider: some View {
        Rectangle()
            .fill(ink.opacity(0.17))
            .frame(width: 0.7, height: 31)
    }

    private func cell(_ figure: Figure, value: String, label: LocalizedStringKey, identifier: String) -> some View {
        Button { onTapped(figure) } label: {
            VStack(spacing: 0) {
                Text(value)
                    .font(.system(size: 24.5, weight: .semibold))
                    .tracking(-1)
                    .foregroundStyle(ink)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                Text(label)
                    .font(.system(size: 14))
                    .tracking(-0.25)
                    .foregroundStyle(sub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

extension HomeFigures {
    struct Figures: Equatable {
        let bottleCount: Int
        let readyCount: Int
        let favoriteCount: Int
        let totalValue: Double
    }
}

#Preview {
    HomeFigures(
        figures: .init(bottleCount: 18, readyCount: 5, favoriteCount: 3, totalValue: 2434),
        onTapped: { _ in }
    )
}
