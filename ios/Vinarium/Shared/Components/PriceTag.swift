import SwiftUI

/// The red tag that runs off a wine card's right edge, as if wrapped around it: a price, or
/// on the home a word or a count. The card pins it to its trailing edge, without a margin.
struct PriceTag: View {
    let content: Content
    /// Smaller, for the cave's low cards.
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
        HStack(spacing: 5) {
            switch content {
            case let .count(count):
                Text(verbatim: "× \(count)").monospacedDigit()
                    .accessibilityLabel(Text("\(count) bouteilles en cave"))
            case let .price(price):
                Circle().frame(width: 4, height: 4).accessibilityHidden(true)
                // The currency sign sits against the figure: the space before it is dropped.
                Text(verbatim: price.replacing(/\s+(?=\D+$)/, with: "")).monospacedDigit()
            case let .label(label):
                Text(label)
            }
        }
        .font((compact ? Font.caption : .footnote).weight(.semibold))
        .textCase(.uppercase)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .foregroundStyle(.white)
        .padding(.vertical, compact ? 2.5 : 3.5)
        .padding(.leading, pointed ? 10 : 7)
        .padding(.trailing, 10)
        .background(Color(hex: 0xBD1837))
        // The band runs off the card's edge and turns around it: its end darkens as it bends away.
        .overlay(alignment: .trailing) {
            LinearGradient(colors: [.clear, .black.opacity(0.3)], startPoint: .leading, endPoint: .trailing)
                .frame(width: 6)
                .accessibilityHidden(true)
        }
        .clipShape(Outline(pointed: pointed))
    }

    private var pointed: Bool {
        if case .price = content { return true }
        return false
    }

    /// Pointed on the left when it carries a price, rounded there otherwise, and cut square
    /// on the right, where it meets the card's edge and turns around it.
    private struct Outline: Shape {
        let pointed: Bool

        func path(in rect: CGRect) -> Path {
            guard pointed else {
                return Path(
                    roundedRect: rect,
                    cornerRadii: .init(topLeading: 5, bottomLeading: 5, bottomTrailing: 0, topTrailing: 0)
                )
            }
            var path = Path()
            path.move(to: .init(x: 0, y: rect.midY))
            path.addLine(to: .init(x: 10, y: 0))
            path.addLine(to: .init(x: rect.maxX, y: 0))
            path.addLine(to: .init(x: rect.maxX, y: rect.maxY))
            path.addLine(to: .init(x: 10, y: rect.maxY))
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
