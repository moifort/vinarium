import SwiftUI

/// A bottle leaning to the right, turned around its label, which lands on `center`:
/// the framing of the home's cards, for cards of other shapes.
struct TiltedBottle: View {
    let bottle: WinesShowcase.Bottle
    let height: CGFloat
    let center: CGPoint
    var angle = Angle.degrees(12)

    var body: some View {
        let style = bottle.style
        let label = style.labelCenter
        let scale = height / 300
        BottleArtwork(
            style: style, producer: bottle.producer, name: bottle.name, vintage: bottle.vintage,
            appellation: bottle.appellation, height: height, legible: true
        )
        .rotationEffect(angle, anchor: UnitPoint(x: label.x / style.canvasWidth, y: label.y / 300))
        .position(
            x: center.x + style.canvasWidth * scale / 2 - label.x * scale,
            y: center.y + height / 2 - label.y * scale
        )
        .accessibilityHidden(true)
    }
}
