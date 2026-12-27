import SwiftUI

/// The ground of a free slot: cool glass, with the faint outline of a bottle leaning as the
/// bottles beside it do. Every free slot of a size shares one drawing, flattened once per
/// appearance, so a nearly empty cellar scrolls without a gradient or a mask per slot.
struct FreeSlotArt: View {
    let framing: Framing

    enum Framing: Hashable {
        /// A card of the cave's rails, its bottle fading out above the caption.
        case card
        /// A slot of a move, its bottle running down to the edge.
        case thumbnail(width: CGFloat, height: CGFloat)
        /// The glass alone, stretched behind a line of text.
        case band

        var size: CGSize {
            switch self {
            case .card: CGSize(width: CaveRailCard.width, height: CaveRailCard.height)
            case let .thumbnail(width, height): CGSize(width: width, height: height)
            case .band: CGSize(width: 353, height: 64)
            }
        }
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if let image = Self.flattened(framing, colorScheme: colorScheme, displayScale: displayScale) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            FreeSlotDrawing(framing: framing)
        }
    }

    private struct ArtKey: Hashable {
        let framing: Framing
        let dark: Bool
        let scale: Int
    }

    @MainActor private static var artCache: [ArtKey: UIImage] = [:]

    @MainActor
    private static func flattened(_ framing: Framing, colorScheme: ColorScheme, displayScale: CGFloat) -> UIImage? {
        let scale = max(1, Int(displayScale.rounded()))
        let key = ArtKey(framing: framing, dark: colorScheme == .dark, scale: scale)
        if let hit = artCache[key] { return hit }
        let renderer = ImageRenderer(
            content: FreeSlotDrawing(framing: framing)
                .frame(width: framing.size.width, height: framing.size.height)
                .clipped()
                .environment(\.colorScheme, colorScheme)
        )
        renderer.scale = CGFloat(scale)
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        artCache[key] = image
        return image
    }
}

private struct FreeSlotDrawing: View {
    let framing: FreeSlotArt.Framing

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        ZStack {
            LinearGradient(
                colors: dark
                    ? [Color(hex: 0x334A63), Color(hex: 0x223142), Color(hex: 0x121921)]
                    : [Color(hex: 0xC1D9E7), Color(hex: 0xDCEAF2), Color(hex: 0xC8DCE9)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            EllipticalGradient(
                colors: [dark ? Color(hex: 0x73909D).opacity(0.27) : Color(hex: 0xEFF6FF), .clear],
                center: UnitPoint(x: 0.76, y: 0), startRadiusFraction: 0, endRadiusFraction: 0.66
            )
            switch framing {
            case .card:
                bottle(lean: 14, x: 14, y: -8, unit: framing.size.width / 166)
                    .mask {
                        LinearGradient(
                            stops: [.init(color: .black, location: 0.36), .init(color: .clear, location: 0.71)],
                            startPoint: .top, endPoint: .bottom
                        )
                    }
            case let .thumbnail(width, height):
                let scale = min(width / 56, height / 72) * 0.54
                bottle(
                    lean: -20,
                    x: (width * 0.46) / scale - 26,
                    y: (height * 0.55) / scale - 56,
                    unit: scale
                )
            case .band: EmptyView()
            }
        }
    }

    /// `unit` is the size of a point of the card's own drawing, 166 points wide.
    private func bottle(lean: Double, x: CGFloat, y: CGFloat, unit: CGFloat) -> some View {
        let glass = Color(hex: colorScheme == .dark ? 0xCAEBFF : 0x527F98)
        return GeometryReader { _ in
            FreeBottleShape()
                .fill(LinearGradient(
                    stops: [
                        .init(color: glass.opacity(0.045), location: 0),
                        .init(color: glass.opacity(0.15), location: 0.19),
                        .init(color: glass.opacity(0.035), location: 0.51),
                        .init(color: glass.opacity(0.01), location: 1),
                    ],
                    startPoint: .leading, endPoint: .trailing
                ))
                .overlay { FreeBottleShape().stroke(glass.opacity(0.35), lineWidth: framing == .card ? 1.25 : 2.1) }
                .frame(width: 52, height: 119)
                .rotationEffect(.degrees(lean), anchor: UnitPoint(x: 26 / 52, y: 56 / 119))
                .offset(x: x, y: y)
                .scaleEffect(unit, anchor: .topLeading)
        }
    }
}

/// A Bordeaux's neck and shoulders, the body as wide as the frame; the foot runs on
/// below the card.
private struct FreeBottleShape: Shape {
    private static let outline: Path = {
        let contour = BottleContour.bordeaux
        let unit = 26 / contour.radius
        let top = 39 - (contour.shoulder.start + 28) * unit
        return contour.path(x: 26, top: top, bottom: top + contour.height * unit)
    }()

    func path(in _: CGRect) -> Path { Self.outline }
}

#Preview {
    VStack(spacing: 12) {
        FreeSlotArt(framing: .card).frame(width: 166, height: 110).clipShape(.rect(cornerRadius: 16))
        FreeSlotArt(framing: .thumbnail(width: 56, height: 72)).frame(width: 56, height: 72).clipShape(.rect(cornerRadius: 12))
        FreeSlotArt(framing: .band).frame(width: 353, height: 64).clipShape(.rect(cornerRadius: 16))
    }
}
