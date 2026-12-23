import SwiftUI

/// One bottle of the photo, drawn whole with its label. A squat decanter is drawn
/// smaller rather than wider than its column.
struct ScannedBottleView: View {
    let look: WineSheetPreview
    let height: CGFloat
    var maxWidth: CGFloat = .infinity

    var body: some View {
        let bottle = WineDetailPage.Content.Hero.of(look).bottle
        let ratio = bottle.style.outline.width / 300
        BottleArtwork(
            style: bottle.style,
            producer: bottle.text.producer,
            name: bottle.text.name,
            vintage: bottle.text.vintage,
            appellation: bottle.text.appellation,
            classification: bottle.text.classification,
            height: min(height, maxWidth / ratio)
        )
    }
}

/// The first bottles of the batch side by side, one per wine, standing in the landscape.
struct ScannedBottleStack: View {
    let looks: [WineSheetPreview]
    let height: CGFloat

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(looks.prefix(5).enumerated()), id: \.element.id) { index, look in
                ScannedBottleView(look: look, height: index.isMultiple(of: 2) ? height : height * 0.86, maxWidth: 60)
                    .frame(width: 58)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 40) {
        HStack(alignment: .bottom) {
            ForEach(DetectedWine.mixed) { ScannedBottleView(look: $0.look, height: 84, maxWidth: 52) }
        }
        ScannedBottleStack(looks: DetectedWine.mixed.map(\.look), height: 117)
    }
    .padding()
}
