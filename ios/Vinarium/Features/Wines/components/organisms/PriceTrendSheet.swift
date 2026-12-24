import SwiftUI

/// The price in full: a finger on the curve reads any month, and the owner corrects
/// what the bottle cost at entry.
struct PriceTrendSheet: View {
    let trend: PriceTrend
    var canEdit = true
    /// Saves the corrected entry price, in euros.
    let onSave: (Double) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var typed: String
    @State private var read: Int?
    @FocusState private var isTyping: Bool

    init(trend: PriceTrend, canEdit: Bool = true, onSave: @escaping (Double) async -> Void) {
        self.trend = trend
        self.canEdit = canEdit
        self.onSave = onSave
        _typed = State(initialValue: Money.editableTextFromEur(trend.entry.price))
    }

    /// The corrected price in euros; nil while it is the one on record, or not a price.
    private var corrected: Double? {
        guard typed != Money.editableTextFromEur(trend.entry.price),
              let amount = Money.number(typed), amount > 0 else { return nil }
        return Money.toEur(amount)
    }

    private var shown: PriceTrend.Point { read.map { trend.points[$0] } ?? trend.current }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    figures.padding(.horizontal, 20)
                    chart.padding(.top, 8)
                    rows.padding(.horizontal, 20).padding(.top, 14)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle("Prix")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) { dismiss() }
                }
                if let corrected {
                    ToolbarItem(placement: .confirmationAction) {
                        AsyncToolbarButton(title: "Enregistrer", systemImage: "checkmark") {
                            isTyping = false
                            await onSave(corrected)
                        }
                        .accessibilityIdentifier("price-entry-save")
                    }
                }
            }
        }
        .keyboardRaisedDetent(resting: .height(490), editing: isTyping ? "entry" : nil, text: typed)
        .onChange(of: trend) { typed = Money.editableTextFromEur(trend.entry.price) }
    }

    private var figures: some View {
        let difference = shown.price - trend.entry.price
        let change = shown.price / trend.entry.price - 1
        let direction = PriceTrend.direction(of: change)
        let percent = PriceTrend.label(for: change)
        return VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: read == nil ? String(localized: "Prix actuel") : Self.month(shown.date))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(verbatim: Money.glued(shown.price))
                .font(.system(size: 38, weight: .bold))
                .tracking(-1.4)
            Text(verbatim: direction == .flat
                ? percent
                : "\(difference > 0 ? "+" : "−")\(Money.glued(abs(difference))) · \(percent)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(direction.tint)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("price-figures")
    }

    // MARK: - Chart

    private var chart: some View {
        VStack(spacing: 6) {
            GeometryReader { proxy in
                let curve = PriceCurve.points(trend, x: 20...max(21, proxy.size.width - 20), y: 10...132)
                Canvas { context, size in draw(curve, in: context, size: size) }
                    .contentShape(.rect)
                    // Horizontal only: a drag down still closes the sheet.
                    .gesture(
                        DragGesture(minimumDistance: 6)
                            .onChanged { value in
                                guard read != nil || abs(value.translation.width) > abs(value.translation.height) else { return }
                                read = curve.indices.min { abs(curve[$0].x - value.location.x) < abs(curve[$1].x - value.location.x) }
                            }
                            .onEnded { _ in read = nil }
                    )
            }
            .frame(height: 150)
            .sensoryFeedback(.selection, trigger: read) { $1 != nil }
            HStack {
                Text(verbatim: Self.month(trend.entry.date))
                Spacer()
                Text(verbatim: Self.month(trend.current.date))
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
        }
        .accessibilityHidden(true)
    }

    private func draw(_ curve: [CGPoint], in context: GraphicsContext, size: CGSize) {
        guard let first = curve.first, let last = curve.last else { return }
        let tint = trend.direction.tint
        let line = PriceCurve.line(curve)
        var area = line
        area.addLine(to: CGPoint(x: last.x, y: size.height))
        area.addLine(to: CGPoint(x: first.x, y: size.height))
        area.closeSubpath()
        context.fill(area, with: .linearGradient(
            Gradient(colors: [tint.opacity(0.3), tint.opacity(0)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
        ))
        // The entry price, to read every month against.
        var level = Path()
        level.move(to: first)
        level.addLine(to: CGPoint(x: last.x, y: first.y))
        context.stroke(level, with: .color(.secondary.opacity(0.75)), style: StrokeStyle(lineWidth: 1.4, dash: [3, 4]))
        context.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
        let point = read.map { curve[$0] } ?? last
        if read != nil {
            var rule = Path()
            rule.move(to: CGPoint(x: point.x, y: 0))
            rule.addLine(to: CGPoint(x: point.x, y: size.height))
            context.stroke(rule, with: .color(.secondary.opacity(0.5)), lineWidth: 1)
        }
        let dot = Path(ellipseIn: CGRect(x: point.x - 4.6, y: point.y - 4.6, width: 9.2, height: 9.2))
        context.fill(dot, with: .color(tint))
        context.stroke(dot, with: .color(Color(.systemBackground)), lineWidth: 2)
    }

    // MARK: - Rows

    private var rows: some View {
        VStack(spacing: 0) {
            row("À l'entrée", date: trend.entry.date) {
                if canEdit {
                    HStack(spacing: 0) {
                        TextField("0", text: $typed)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .focused($isTyping)
                            .frame(minWidth: 44)
                            .fixedSize()
                            .accessibilityLabel("Prix à l'entrée")
                            .accessibilityIdentifier("price-entry-field")
                        Text(verbatim: Money.displayCurrencySymbol)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 12))
                    .contentShape(.rect)
                    .onTapGesture { isTyping = true }
                } else {
                    Text(verbatim: Money.glued(trend.entry.price))
                }
            }
            .id("entry")
            row("Aujourd'hui", date: trend.current.date) {
                Text(verbatim: Money.glued(trend.current.price))
            }
        }
    }

    private func row(_ title: LocalizedStringKey, date: Date, @ViewBuilder value: () -> some View) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(verbatim: date.formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            value().font(.body.weight(.semibold)).monospacedDigit()
        }
        .frame(minHeight: 58)
        .overlay(alignment: .top) { Divider() }
    }

    private static func month(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).year())
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        PriceTrendSheet(trend: .sample(from: 24, to: 34)) { _ in }
    }
}
