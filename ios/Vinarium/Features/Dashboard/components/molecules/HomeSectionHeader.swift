import SwiftUI

/// A home section's title, large and bold. When the section leads to a whole list, a
/// small secondary chevron follows the title and the whole title opens it.
struct HomeSectionHeader: View {
    let title: LocalizedStringKey
    var onTapped: (() -> Void)?

    var body: some View {
        Group {
            if let onTapped {
                Button(action: onTapped) {
                    label(chevron: true)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Tout voir"))
            } else {
                label(chevron: false)
            }
        }
        .accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22)
    }

    private func label(chevron: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.system(size: 23, weight: .bold))
                .tracking(-0.8)
                .foregroundStyle(.primary)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 4)
    }
}

/// The purple haze at the top of an empty cellar's home, around its turning bottle,
/// fading into the page's ground as it scrolls away.
struct HomeAmbience: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let (ground, left, right) = (
            Color(red: 0.31, green: 0.05, blue: 0.2).opacity(0.5),
            Color(red: 0.48, green: 0.09, blue: 0.29).opacity(0.78),
            Color(red: 0.36, green: 0.11, blue: 0.41).opacity(0.62)
        )
        ZStack {
            LinearGradient(
                colors: [ground, .clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.85)
            )
            EllipticalGradient(
                colors: [left, .clear],
                center: UnitPoint(x: 0.3, y: 0.3),
                startRadiusFraction: 0,
                endRadiusFraction: 0.5
            )
            EllipticalGradient(
                colors: [right, .clear],
                center: UnitPoint(x: 0.8, y: 0.18),
                startRadiusFraction: 0,
                endRadiusFraction: 0.45
            )
        }
        .blur(radius: 30)
        .opacity(colorScheme == .dark ? 1 : 0.8)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview("Header") {
    VStack(spacing: 24) {
        HomeSectionHeader(title: "Dégustations récentes", onTapped: {})
        HomeSectionHeader(title: "Mes favoris")
    }
}

#Preview("Ambience") {
    HomeAmbience()
        .frame(height: 760)
        .ignoresSafeArea()
}
