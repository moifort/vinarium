import SwiftUI

/// The red tag that runs off a wine card's right edge, as if wrapped around it: a price, or
/// on the home a word or a count. The card pins it to its trailing edge, without a margin.
/// Compact, it is a small label of its own, set off the edge beside a slot's tag.
struct PriceTag: View {
    let content: Content
    /// On the cave's cards: as tall as a slot's tag, to stand on its left.
    var compact = false

    enum Content {
        /// Pointed on the left, with a price already formatted ("26 €").
        case price(String)
        /// A word, when there is no price ("Chercher").
        case label(LocalizedStringKey)
        /// How many bottles of the wine stand in the cellar ("× 9").
        case count(Int)
    }

    var body: some View {
        HStack(spacing: compact ? 4 : 5) {
            switch content {
            case let .count(count):
                Text(verbatim: "× \(count)").monospacedDigit()
                    .accessibilityLabel(Text("\(count) bouteilles en cave"))
            case let .price(price):
                Circle().frame(width: compact ? 3.5 : 4, height: compact ? 3.5 : 4).accessibilityHidden(true)
                // The currency sign sits against the figure: the space before it is dropped.
                Text(verbatim: price.replacing(/\s+(?=\D+$)/, with: "")).monospacedDigit()
            case let .label(label):
                Text(label)
            }
        }
        // A slot's tag keeps its size whatever the text size: the label beside it does too.
        .font(compact ? .system(size: 11.5, weight: .semibold) : .footnote.weight(.semibold))
        .textCase(.uppercase)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .foregroundStyle(.white)
        .padding(.vertical, compact ? 0 : 3.5)
        .padding(.leading, compact ? 9 : pointed ? 10 : 7)
        .padding(.trailing, compact ? 6 : 10)
        .frame(minHeight: compact ? 20 : nil)
        .background(Color(hex: 0xBD1837))
        // The band runs off the card's edge and turns around it: its end darkens as it bends away.
        .overlay(alignment: .trailing) {
            if !compact {
                LinearGradient(colors: [.clear, .black.opacity(0.3)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 6)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(Outline(pointed: pointed, point: compact ? 8 : 10, trailingRadius: compact ? 4 : 0))
    }

    private var pointed: Bool {
        if case .price = content { return true }
        return false
    }

    /// Pointed on the left when it carries a price, rounded there otherwise, and cut square
    /// on the right, where it meets the card's edge and turns around it, or rounded off the edge.
    private struct Outline: Shape {
        let pointed: Bool
        let point: CGFloat
        let trailingRadius: CGFloat

        func path(in rect: CGRect) -> Path {
            guard pointed else {
                return Path(
                    roundedRect: rect,
                    cornerRadii: .init(topLeading: 5, bottomLeading: 5, bottomTrailing: 0, topTrailing: 0)
                )
            }
            var path = Path()
            path.move(to: .init(x: 0, y: rect.midY))
            path.addLine(to: .init(x: point, y: 0))
            path.addArc(
                tangent1End: .init(x: rect.maxX, y: 0), tangent2End: .init(x: rect.maxX, y: rect.maxY),
                radius: trailingRadius
            )
            path.addArc(
                tangent1End: .init(x: rect.maxX, y: rect.maxY), tangent2End: .init(x: point, y: rect.maxY),
                radius: trailingRadius
            )
            path.addLine(to: .init(x: point, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }
}

#Preview {
    VStack(alignment: .trailing, spacing: 12) {
        PriceTag(content: .price("26 €"))
        PriceTag(content: .price("1 250 €"), compact: true)
        PriceTag(content: .label("Chercher"))
        PriceTag(content: .count(9))
    }
    .padding()
}
