import SwiftUI

/// A free slot on a cave rail, the size of the bottles beside it: a faint outline of a
/// bottle in cool glass, its column, and a plus that says it can be filled.
struct CaveFreeSlotCard: View {
    /// The column ("02"), or the run of free slots a reserve gathers ("C08–42").
    let tag: String
    /// What VoiceOver reads: "A02".
    let spokenPosition: String
    let identifier: String
    var onTap: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale

    private static let ink = Color(light: 0x254E66, dark: 0xECF5FF)

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Text("Place libre")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(plusFill, in: .circle)
                    .overlay { Circle().strokeBorder(.white.opacity(colorScheme == .dark ? 0.32 : 0.8), lineWidth: 0.7) }
                    .accessibilityHidden(true)
            }
            .padding(.leading, 12)
            .padding(.trailing, 9)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.top, typeSize.isAccessibilitySize ? 44 : 0)
            .background { art }
            .overlay(alignment: .topTrailing) {
                HomeWinePosition(position: .slot(tag), compact: true, dense: true)
                    .background(.white.opacity(colorScheme == .dark ? 0.06 : 0.22), in: .rect(cornerRadius: 4))
                    .padding([.top, .trailing], 9)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Self.ink)
            .frame(width: CaveRailCard.width, height: typeSize.isAccessibilitySize ? nil : CaveRailCard.height)
            .frame(minHeight: CaveRailCard.height)
            .clipShape(.rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text("Emplacement libre \(spokenPosition)"))
        .accessibilityIdentifier(identifier)
    }

    private var plusFill: Color {
        colorScheme == .dark ? Color(hex: 0xE1FAFF).opacity(0.17) : .white.opacity(0.66)
    }

    /// Every free slot shares one drawing: flattened once per appearance, as the bottles'
    /// cards are, so a nearly empty cave scrolls without a gradient or a mask per card.
    @ViewBuilder
    private var art: some View {
        if let image = Self.cachedArt(colorScheme: colorScheme, displayScale: displayScale) {
            Image(uiImage: image).resizable()
        } else {
            FreeSlotArt()
        }
    }

    private struct ArtKey: Hashable {
        let dark: Bool
        let scale: Int
    }

    @MainActor private static var artCache: [ArtKey: UIImage] = [:]

    @MainActor
    private static func cachedArt(colorScheme: ColorScheme, displayScale: CGFloat) -> UIImage? {
        let scale = max(1, Int(displayScale.rounded()))
        let key = ArtKey(dark: colorScheme == .dark, scale: scale)
        if let hit = artCache[key] { return hit }
        let renderer = ImageRenderer(
            content: FreeSlotArt()
                .frame(width: CaveRailCard.width, height: CaveRailCard.height)
                .environment(\.colorScheme, colorScheme)
        )
        renderer.scale = CGFloat(scale)
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        artCache[key] = image
        return image
    }
}

/// The cool ground and the bottle's outline, close up and tilted as the bottles are,
/// fading out before the caption.
private struct FreeSlotArt: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let glass = Color(hex: dark ? 0xCAEBFF : 0x527F98)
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
            GeometryReader { geometry in
                let scale = geometry.size.width / 166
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
                    .overlay { FreeBottleShape().stroke(glass.opacity(0.35), lineWidth: 1.25) }
                    .frame(width: 52, height: 119)
                    .rotationEffect(.degrees(14), anchor: UnitPoint(x: 26 / 52, y: 56 / 119))
                    .offset(x: 14, y: -8)
                    .scaleEffect(scale, anchor: .topLeading)
            }
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.36), .init(color: .clear, location: 0.71)],
                    startPoint: .top, endPoint: .bottom
                )
            }
        }
    }
}

/// The neck and shoulders of the mockup's bottle, open at the bottom of the card.
private struct FreeBottleShape: Shape {
    func path(in _: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 18, y: 0))
        path.addLine(to: CGPoint(x: 18, y: 17))
        path.addCurve(to: CGPoint(x: 0, y: 48), control1: CGPoint(x: 18, y: 31), control2: CGPoint(x: 0, y: 26))
        path.addLine(to: CGPoint(x: 0, y: 119))
        path.addLine(to: CGPoint(x: 52, y: 119))
        path.addLine(to: CGPoint(x: 52, y: 48))
        path.addCurve(to: CGPoint(x: 34, y: 17), control1: CGPoint(x: 52, y: 26), control2: CGPoint(x: 34, y: 31))
        path.addLine(to: CGPoint(x: 34, y: 0))
        path.closeSubpath()
        return path
    }
}

#Preview("Places libres") {
    HStack(spacing: 10) {
        CaveFreeSlotCard(tag: "02", spokenPosition: "A02", identifier: "a")
        CaveFreeSlotCard(tag: "C08–42", spokenPosition: "C08–42", identifier: "b")
    }
    .padding()
}
