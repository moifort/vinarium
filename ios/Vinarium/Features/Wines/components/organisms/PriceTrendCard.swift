import SwiftUI

/// What the bottle is worth today over the curve that led there from its entry
/// price, on half a row beside its cellar.
struct PriceTrendCard: View {
    let trend: PriceTrend
    let onTap: () -> Void

    private static let ground = Color(.secondarySystemBackground)

    var body: some View {
        Button(action: onTap) {
            GeometryReader { proxy in
                let curve = points(in: proxy.size.width)
                ZStack(alignment: .topLeading) {
                    Canvas { context, size in draw(curve, in: context, size: size) }
                    words(curve)
                }
            }
            // Read as one: the button says it all below.
            .accessibilityHidden(true)
            .frame(minHeight: 112)
            .background(Self.ground)
            .clipShape(.rect(cornerRadius: 19))
            .contentShape(.rect(cornerRadius: 19))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Prix actuel")
        .accessibilityValue(Text(verbatim: [
            Money.short(trend.current.price), PriceTrend.label(for: trend.change),
            String(localized: "\(Money.short(trend.entry.price)) à l'entrée"),
        ].joined(separator: ", ")))
        .accessibilityIdentifier("wine-detail-price")
    }

    // MARK: - Words

    @ViewBuilder private func words(_ curve: [CGPoint]) -> some View {
        let secondary = PriceTrend.Direction.flat.tint
        text(String(localized: "Prix actuel"), size: 13.5, weight: .medium, color: secondary, baseline: 25)
            .padding(.leading, 14)
        text(Money.short(trend.current.price), size: 26, weight: .bold, color: .primary, baseline: 52)
            .padding(.leading, 14)
        // Centred over the point, clear of the curve just before it.
        let foot = curve.last ?? .zero
        let peak = curve.filter { $0.x > foot.x - 29 }.map(\.y).min() ?? foot.y
        text(PriceTrend.label(for: trend.change), size: 15, weight: .semibold, color: trend.direction.tint, baseline: peak - 12)
            .alignmentGuide(.leading) { $0[HorizontalAlignment.center] - foot.x }
        text(String(localized: "\(Money.short(trend.entry.price)) à l'entrée"), size: 12.5, weight: .regular, color: secondary, baseline: 102)
            .padding(.leading, 14)
    }

    private func text(
        _ content: String, size: CGFloat, weight: Font.Weight, color: Color, baseline: CGFloat
    ) -> some View {
        Text(verbatim: content).modifier(Words(size: size, weight: weight, color: color, baseline: baseline))
    }

    /// One line whose baseline sits at a height of the card.
    private struct Words: ViewModifier {
        let size: CGFloat
        let weight: Font.Weight
        let color: Color
        let baseline: CGFloat

        func body(content: Content) -> some View {
            content
                .font(.system(size: size, weight: weight))
                .monospacedDigit()
                .tracking(-size * 0.025)
                .foregroundStyle(color)
                .lineLimit(1)
                .alignmentGuide(.top) { $0[.firstTextBaseline] - baseline }
        }
    }

    // MARK: - Curve

    private func points(in total: CGFloat) -> [CGPoint] {
        let isFlat = trend.direction == .flat
        return PriceCurve.points(trend, x: 0...max(1, total - 35), y: isFlat ? 68...76 : 63...83)
    }

    /// A crisp line over a tint that fades to the bottom.
    private func draw(_ curve: [CGPoint], in context: GraphicsContext, size: CGSize) {
        guard let first = curve.first, let last = curve.last else { return }
        let tint = trend.direction.tint
        var line = PriceCurve.line(curve)
        line.addLine(to: CGPoint(x: size.width, y: last.y))

        var area = line
        area.addLine(to: CGPoint(x: size.width, y: size.height))
        area.addLine(to: CGPoint(x: first.x, y: size.height))
        area.closeSubpath()
        context.fill(area, with: .linearGradient(
            Gradient(stops: [
                .init(color: tint.opacity(0.5), location: 0), .init(color: tint.opacity(0.2), location: 0.5),
                .init(color: tint.opacity(0), location: 1),
            ]),
            startPoint: CGPoint(x: 0, y: curve.map(\.y).min() ?? 0), endPoint: CGPoint(x: 0, y: size.height)
        ))
        context.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
        context.stroke(line.offsetBy(dx: 0, dy: -0.7), with: .color(.white.opacity(0.45)), lineWidth: 0.7)
        let dot = Path(ellipseIn: CGRect(x: last.x - 4.6, y: last.y - 4.6, width: 9.2, height: 9.2))
        context.fill(dot, with: .color(tint))
        context.stroke(dot, with: .color(Self.ground), lineWidth: 2)
    }
}

extension PriceTrend {
    /// Monthly readings drifting from one price to another, for previews and tests.
    static func sample(from entry: Double, to current: Double, months: Int = 15) -> PriceTrend {
        let drift = [0, 0.05, 0.12, 0.08, 0.1, 0.2, 0.33, 0.28, 0.42, 0.4, 0.55, 0.5, 0.68, 0.74, 0.85, 1]
        let end = Date(timeIntervalSince1970: 1_796_083_200)
        let points = (0...months).map { index in
            let share = index == months ? 1 : drift[index * (drift.count - 1) / months]
            return Point(
                price: entry + (current - entry) * share,
                date: Calendar.current.date(byAdding: .month, value: index - months, to: end) ?? end
            )
        }
        return PriceTrend(points: points)!
    }
}

#Preview {
    LazyVGrid(columns: [GridItem(spacing: 8), GridItem()], spacing: 8) {
        PriceTrendCard(trend: .sample(from: 24, to: 34)) {}
        PriceTrendCard(trend: .sample(from: 58, to: 49)) {}
        PriceTrendCard(trend: .sample(from: 48, to: 50)) {}
        PriceTrendCard(trend: .sample(from: 95, to: 118, months: 1)) {}
        PriceTrendCard(trend: .sample(from: 2800, to: 3500)) {}
        PriceTrendCard(trend: .sample(from: 12450, to: 24600)) {}
    }
    .padding(20)
}
