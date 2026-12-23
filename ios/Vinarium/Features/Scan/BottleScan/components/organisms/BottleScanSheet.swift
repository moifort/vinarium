import SwiftUI

/// The shape shared by the pages of the flow: a landscape under the bar, then a sheet
/// that overlaps it, with its title in serif letters.
struct BottleScanSheet<Hero: View, Content: View, Dock: View>: View {
    let heroHeight: CGFloat
    @ViewBuilder let hero: Hero
    @ViewBuilder let content: Content
    @ViewBuilder let dock: Dock

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                content
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 12)
                    .background(Color(.systemBackground), in: .scanSheet)
                    .padding(.top, -BottleScanSheetTitle.overlap)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color(.systemBackground))
        .modifier(ClearBarOverHero(heroHeight: heroHeight))
        .scrollEdgeEffectHidden(true, for: .bottom)
        .safeAreaInset(edge: .bottom, spacing: 0) { dock }
    }
}

extension Shape where Self == UnevenRoundedRectangle {
    /// The top of the sheet over the landscape.
    static var scanSheet: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 33, topTrailingRadius: 33, style: .continuous)
    }
}

/// The title at the head of a sheet of the flow.
struct BottleScanSheetTitle: View {
    /// How far the sheet goes up over the landscape.
    static let overlap: CGFloat = 34

    let title: Text

    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 32

    init(_ title: LocalizedStringKey) { self.title = Text(title) }
    /// A bottle's own name.
    init(verbatim name: String) { title = Text(verbatim: name) }

    var body: some View {
        title
            .font(.system(size: size, weight: .medium, design: .serif))
            .tracking(-1.1)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    BottleScanSheet(heroHeight: 163) {
        HeroLandscape(hero: .preview, height: 163)
    } content: {
        BottleScanSheetTitle("Vérifier les bouteilles")
    } dock: {
        BottleScanDock(title: "Terminé")
    }
}
