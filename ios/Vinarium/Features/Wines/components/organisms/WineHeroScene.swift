import SwiftUI

/// The head of a bottle's page: its landscape, stretched when the page is pulled down,
/// and the bottle standing in it. The wine's page and the page checked after a scan
/// share it, each at its own height.
struct WineHeroScene: View {
    let hero: WineDetailPage.Content.Hero
    let height: CGFloat
    let bottleHeight: CGFloat
    /// Where the bottle's top stands, below the top of the landscape.
    let bottleTop: CGFloat

    var body: some View {
        ZStack(alignment: .top) {
            HeroLandscape(hero: hero, height: height)
            BottleArtwork(
                style: hero.bottle.style,
                producer: hero.bottle.text.producer,
                name: hero.bottle.text.name,
                vintage: hero.bottle.text.vintage,
                appellation: hero.bottle.text.appellation,
                classification: hero.bottle.text.classification,
                height: bottleHeight
            )
            .background(alignment: .bottom) {
                Ellipse()
                    .fill(Color(hex: 0x180716).opacity(0.8))
                    .frame(width: min(150, bottleHeight * 0.6), height: 13)
                    .blur(radius: 5)
                    .offset(y: 4)
            }
            .padding(.top, bottleTop)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
    }
}

/// The landscape alone, stretched when the page is pulled down.
struct HeroLandscape: View {
    let hero: WineDetailPage.Content.Hero
    let height: CGFloat

    var body: some View {
        let height = height
        landscape
            .frame(height: height)
            .visualEffect { view, proxy in
                let pull = max(proxy.frame(in: .scrollView).minY, 0)
                return view.scaleEffect(1 + pull / height, anchor: .bottom)
            }
    }

    /// The same landscape as on the home, with a painting if the catalogue is unavailable.
    @ViewBuilder
    private var landscape: some View {
        if hero.photo != nil || hero.awaitsOrigin {
            VineyardPhoto(entry: hero.photo, layout: .sheet)
        } else {
            VineyardLandscape(scene: hero.scene, layout: .page)
        }
    }
}

#Preview {
    WineHeroScene(hero: .preview, height: 310, bottleHeight: 253, bottleTop: 14)
}
