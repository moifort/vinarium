import SwiftUI

/// A home section's title, large and bold, with "Tout voir" in wine red on its right
/// when the section leads to a whole list.
struct HomeSectionHeader: View {
    let title: LocalizedStringKey
    /// How many items the section holds, set lighter after the title.
    var count: Int? = nil
    var onTapped: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                    .font(.system(size: 23, weight: .bold))
                    .tracking(-0.8)
                if let count {
                    Text(verbatim: String(count))
                        .font(.system(size: 23, weight: .regular))
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let onTapped {
                Button("Tout voir", action: onTapped)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.wine)
                    .buttonStyle(.plain)
                    .padding(.vertical, 6)
                    .padding(.leading, 8)
                    .contentShape(.rect)
            }
        }
        .padding(.horizontal, 22)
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
        HomeSectionHeader(title: "Ajouts récents", onTapped: {})
        HomeSectionHeader(title: "Mes favoris")
    }
}

#Preview("Ambience") {
    HomeAmbience()
        .frame(height: 760)
        .ignoresSafeArea()
}
