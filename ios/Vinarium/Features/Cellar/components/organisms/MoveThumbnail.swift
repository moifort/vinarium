import SwiftUI

/// A slot of the cellar a bottle moves in: the bottle close up and its column, nothing else.
struct MoveThumbnail: View {
    let content: Content
    /// The column ("02"), nil for a bottle without a slot.
    var column: String?
    let size: CGSize
    var ring: Ring?

    enum Content: Equatable {
        /// `count` bottles of the wine stand there, without a slot.
        case bottle(CaveCuveeCard.Item, count: Int = 1)
        case free
    }

    enum Ring {
        /// The bottle being moved.
        case moved
        /// The free slot to fill.
        case target

        var color: Color {
            switch self {
            case .moved: Color(light: 0x8B2442, dark: 0xD2D0D5)
            case .target: Color(light: 0x8FB9CF, dark: 0x5B93AD)
            }
        }
    }

    static let radius: CGFloat = 12

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            switch content {
            case let .bottle(item, _):
                CaveCardArt(artwork: item.artwork, style: item.style, size: size, framing: .thumbnail)
            case .free:
                FreeSlotArt(framing: .thumbnail(width: size.width, height: size.height))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(.rect(cornerRadius: Self.radius, style: .continuous))
        .overlay(alignment: .topTrailing) { corner.padding(4) }
        .overlay {
            if let ring {
                RoundedRectangle(cornerRadius: Self.radius + 4, style: .continuous)
                    .strokeBorder(ring.color, lineWidth: 2.5)
                    .padding(-4)
            }
        }
        .contentShape(.rect)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var corner: some View {
        if case let .bottle(_, count) = content, count > 1 {
            CellarCountTag(count: count)
                .accessibilityHidden(true)
        } else if let column {
            HomeWinePosition(position: .slot(column), compact: true, dense: true)
                .background(ground, in: .rect(cornerRadius: 4))
                .foregroundStyle(content == .free ? CaveFreeSlotCard.ink : Color(light: 0x68182F, dark: 0xFFFFFF))
                .accessibilityHidden(true)
        }
    }

    private var ground: Color {
        let dark = colorScheme == .dark
        return content == .free
            ? .white.opacity(dark ? 0.07 : 0.3)
            : dark ? .black.opacity(0.6) : .white.opacity(0.86)
    }
}

#Preview {
    let size = CGSize(width: 56, height: 72)
    HStack(spacing: 12) {
        MoveThumbnail(content: .bottle(.previews[0]), column: "01", size: size, ring: .moved)
        MoveThumbnail(content: .bottle(.previews[1]), column: "02", size: size)
        MoveThumbnail(content: .free, column: "03", size: size)
        MoveThumbnail(content: .free, column: "04", size: size, ring: .target)
        MoveThumbnail(content: .bottle(.cupboard[1], count: 2), size: size)
    }
    .padding()
}
