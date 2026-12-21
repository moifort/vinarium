import SwiftUI

/// One wine as a compact rectangular card on a cave row rail: the bottle framed close
/// on the left, bordered column or slot tags in the top trailing corner, and no
/// quantity ribbon — the tags already carry how many bottles sit on the row.
struct CaveRailCard: View {
    let item: CaveCuveeCard.Item
    /// The bottle tapped on this row (the row's first bottle for this wine).
    let bottleId: String
    /// Column runs ("01", "05", "01–03") on a single-row rail, or full runs ("C08–10")
    /// on a multi-row block or cellar rail.
    let positions: [String]
    /// Unique identifier suffix for this row, since one wine can appear on several rows.
    let rowId: String
    var onOpen: (String) -> Void = { _ in }
    var onTakeOut: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    static let width: CGFloat = 166
    static let height: CGFloat = 110
    /// The bottle's drawn height, cropped by the card to its label.
    static let bottleHeight: CGFloat = 204

    var body: some View {
        Button { onOpen(bottleId) } label: {
            ZStack(alignment: .bottomLeading) {
                HomeWineBackdrop(tint: item.artwork.tint, square: true)
                illustration
                caption
            }
            .overlay(alignment: .topTrailing) {
                if !positions.isEmpty {
                    tags
                        .frame(maxWidth: Self.width * 0.60, alignment: .trailing)
                        .padding(.top, 9)
                        .padding(.trailing, 9)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: Self.width, height: typeSize.isAccessibilitySize ? nil : Self.height)
            .frame(minHeight: Self.height)
            .clipShape(.rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityIdentifier("cave-rail-card-\(rowId)-\(bottleId)")
        .contextMenu {
            Button("Sortir de la cave", systemImage: "arrow.up.circle", action: onTakeOut)
        }
    }

    private var illustration: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let height = Self.bottleHeight
            let scale = height / 300
            let style = item.artwork.style
            let label = style.labelCenter
            BottleArtwork(
                style: style, producer: item.artwork.producer, name: item.artwork.name,
                vintage: item.artwork.vintage, appellation: item.artwork.appellation,
                height: height, legible: true
            )
            .rotationEffect(
                .degrees(12),
                anchor: UnitPoint(x: label.x / style.canvasWidth, y: label.y / 300)
            )
            .position(
                x: size.width * 0.23 + style.canvasWidth * scale / 2 - label.x * scale,
                y: size.height * 0.40 + height / 2 - label.y * scale
            )
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.44), .init(color: .clear, location: 0.74)],
                    startPoint: .top, endPoint: .bottom
                )
            }
        }
        .clipped()
        .allowsHitTesting(false)
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: item.title)
                .font(.subheadline.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            if let subtitle = item.subtitle {
                Text(verbatim: subtitle)
                    .font(.caption)
                    .tracking(-0.2)
                    .opacity(0.84)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.85)
            }
        }
        .allowsTightening(true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .padding(.bottom, 9)
    }

    private var tags: some View {
        let shown = min(2, positions.count)
        let tint = Color(light: 0x68182F, dark: 0xFFFFFF)
        let fill = colorScheme == .dark ? Color.black.opacity(0.32) : Color.white.opacity(0.34)
        return ViewThatFits(in: .horizontal) {
            ForEach((1...max(1, shown)).reversed(), id: \.self) { count in
                HStack(spacing: 3) {
                    ForEach(positions.prefix(count), id: \.self) { position in
                        HomeWinePosition(position: position, compact: true, dense: true)
                            .background(fill, in: .rect(cornerRadius: 4))
                    }
                    if positions.count > count {
                        Text(verbatim: "+\(positions.count - count)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 4)
                            .frame(minHeight: 20)
                            .background(fill, in: .rect(cornerRadius: 4))
                            .overlay {
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(tint.opacity(0.56), lineWidth: 1)
                            }
                    }
                }
                .fixedSize()
            }
        }
        .foregroundStyle(tint)
    }

    private var accessibilityText: String {
        let slotText = positions.joined(separator: ", ")
        return [item.title, item.subtitle, slotText.isEmpty ? nil : slotText]
            .compactMap(\.self)
            .joined(separator: ", ")
    }
}

/// The row index tab perched on the leading edge of a rail (variant B): flush with
/// the screen's left border, rounded on the right, and echoing the bordered column tags.
struct CaveRowTab: View {
    let label: String

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let tint = Color(light: 0x68182F, dark: 0xFFFFFF)
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 0, bottomLeadingRadius: 0,
            bottomTrailingRadius: 6, topTrailingRadius: 6, style: .continuous
        )
        Text(verbatim: label)
            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
            .tracking(-0.2)
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .frame(minWidth: 25, minHeight: 20)
            .background(Color(.systemBackground).opacity(colorScheme == .dark ? 0.90 : 0.94), in: shape)
            .overlay {
                // Keep the left edge open so the tab sits flush against the screen border.
                shape
                    .strokeBorder(tint.opacity(colorScheme == .dark ? 0.50 : 0.60), lineWidth: 1)
                    .padding(.leading, -1)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.08), radius: 3, x: 1, y: 1.5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview("Cartes de rail") {
    let item = CaveCuveeCard.Item.previews[0]
    let white = CaveCuveeCard.Item.previews[1]
    VStack(alignment: .leading, spacing: 20) {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 10) {
                CaveRailCard(item: item, bottleId: item.wineId, positions: ["01", "05"], rowId: "A")
                CaveRailCard(item: white, bottleId: white.wineId, positions: ["02"], rowId: "A")
            }
            .padding(.leading, 14)
            CaveRowTab(label: "A")
                .offset(y: -10)
        }
        ZStack(alignment: .topLeading) {
            HStack(spacing: 10) {
                CaveRailCard(item: item, bottleId: item.wineId, positions: ["C08–10"], rowId: "A-E")
            }
            .padding(.leading, 14)
            CaveRowTab(label: "A–E")
                .offset(y: -10)
        }
    }
    .padding(.vertical, 24)
}
