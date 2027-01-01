import SwiftUI

/// A bottle framed close on its label, at the head of a row. Flattened once, so that a long
/// list scrolls without drawing it again.
struct BottleThumbnail: View {
    let bottle: WinesShowcase.Bottle
    let size: CGSize
    /// The whole bottle's height, of which the row shows the label.
    let height: CGFloat

    var body: some View {
        CaveCardArt(
            artwork: bottle.artwork, style: bottle.style, size: size,
            // Beers and spirits are wider for their height: drawn shorter, the labels match.
            framing: .row(bottle: bottle.beverageType == .beer || bottle.beverageType == .spirit ? height * 0.86 : height)
        )
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        BottleThumbnail(bottle: .pavillon, size: CGSize(width: 78, height: 88), height: 186)
        BottleThumbnail(bottle: .chouffe, size: CGSize(width: 78, height: 88), height: 186)
        BottleThumbnail(bottle: .hune, size: CGSize(width: 54, height: 60), height: 140)
    }
}
