import SwiftUI

/// Where the wine stands in the cellar: the plan of one cellar with its bottles lit,
/// their coordinates, and the cellar's name. With bottles in several cellars, a tap
/// opens the list of them and a swipe goes from one to the next; the move sheet is
/// then in the tile's menu. Otherwise a tap opens the move sheet.
struct CellarStockTile: View {
    let stocks: [CellarStock]
    /// VoiceOver also announces the time in the cellar shown in the timeline.
    var status: String?
    var onMove: () -> Void = {}

    @State private var selected = 0
    @State private var isPicking = false

    private var current: CellarStock? {
        stocks.isEmpty ? nil : stocks[min(selected, stocks.count - 1)]
    }

    var body: some View {
        if let current {
            Button {
                if stocks.count > 1 { withAnimation(.snappy) { isPicking.toggle() } } else { onMove() }
            } label: {
                label(current)
            }
            .buttonStyle(.plain)
            .simultaneousGesture(swipe)
            .contextMenu {
                if stocks.count > 1 {
                    Button("Déplacer", systemImage: "arrow.up.and.down.and.arrow.left.and.right", action: onMove)
                }
            }
            // The list rises above the tile, rounded as the mockup draws it; a tap
            // anywhere around it closes it.
            .overlay {
                if isPicking {
                    Color.black.opacity(0.001)
                        .frame(width: 2400, height: 2400)
                        .onTapGesture { withAnimation(.snappy) { isPicking = false } }
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .topLeading) {
                if isPicking {
                    picker
                        .background(.regularMaterial, in: .rect(cornerRadius: 24, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(Color(.separator).opacity(0.5), lineWidth: 0.5)
                        }
                        .shadow(color: Color(hex: 0x160916).opacity(0.21), radius: 18, y: 9)
                        .fixedSize()
                        .frame(width: 0, height: 0, alignment: .bottomLeading)
                        .offset(y: -10)
                        .transition(.scale(scale: 0.92, anchor: .bottomLeading).combined(with: .opacity))
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(accessibilityText(current)))
            .accessibilityValue(Text(verbatim: status ?? ""))
            .accessibilityHint(stocks.count > 1 ? Text("Choisir la cave") : Text("Déplacer"))
            .accessibilityAction(named: Text("Déplacer"), onMove)
            .accessibilityIdentifier("wine-detail-slot")
        }
    }

    private func label(_ stock: CellarStock) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Another cellar shows its own waves, and its tags from the top.
            Group {
                switch stock.plan {
                case .zones:
                    VStack(alignment: .leading, spacing: 8) {
                        CellarPlan(plan: stock.plan, pulses: true)
                        reservePositions(stock.positions)
                    }
                case .open:
                    CellarPlan(plan: stock.plan)
                case .dots, .pin:
                    HStack(alignment: .top, spacing: 7) {
                        CellarPlan(plan: stock.plan, pulses: true)
                        Spacer(minLength: 0)
                        slotPositions(stock.positions)
                            .foregroundStyle(Color.winePlanLit)
                            .accessibilityIdentifier("wine-detail-position")
                    }
                }
            }
            .id(stock.id)
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text(stock.name)
                        .font(.body.weight(.semibold))
                        .tracking(-0.5)
                        .lineLimit(2)
                    if stock.plan == .open, stock.count > 1, stocks.count == 1 {
                        CellarCountTag(count: stock.count)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if stocks.count > 1 {
                    Text(verbatim: "\(min(selected, stocks.count - 1) + 1)/\(stocks.count)")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 21, height: 21)
                        .background(.regularMaterial, in: .circle)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 19))
        .overlay {
            if isPicking {
                RoundedRectangle(cornerRadius: 19).strokeBorder(Color.wine.opacity(0.8), lineWidth: 1.5)
            }
        }
        .contentShape(.rect)
    }

    /// The coordinates one under the other: two stand whole, more scroll.
    @ViewBuilder private func slotPositions(_ positions: [String]) -> some View {
        let column = VStack(alignment: .trailing, spacing: 6) { tags(positions) }
        if positions.count > 2 {
            SlotTagScroll(height: 66) { column }
                .fixedSize(horizontal: true, vertical: false)
        } else {
            column
        }
    }

    /// A reserve's coordinates under its plan: on one line when they fit, otherwise on
    /// several that scroll.
    private func reservePositions(_ positions: [String]) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { tags(positions, dense: true) }.fixedSize()
            SlotTagScroll(height: 35) {
                WrappingRow(spacing: 4) { tags(positions, dense: true) }
            }
        }
        .foregroundStyle(Color.winePlanLit)
    }

    private func tags(_ positions: [String], dense: Bool = false) -> some View {
        ForEach(positions, id: \.self) { position in
            HomeWinePosition(position: .slot(position), compact: true, dense: dense)
        }
    }

    /// The coordinates on one line, as many as fit.
    private func positionRow(_ positions: [String], compact: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach((1...max(1, min(3, positions.count))).reversed(), id: \.self) { shown in
                HStack(spacing: 3) {
                    ForEach(positions.prefix(shown), id: \.self) { position in
                        HomeWinePosition(position: .slot(position), compact: compact, dense: true)
                    }
                    if positions.count > shown {
                        Text(verbatim: "+\(positions.count - shown)")
                            .font(.caption2.weight(.semibold))
                    }
                }
                .fixedSize()
            }
        }
        .foregroundStyle(Color.winePlanLit)
    }

    /// One row per cellar: its plan, its name with its count, its coordinates.
    private var picker: some View {
        VStack(spacing: 0) {
            ForEach(Array(stocks.enumerated()), id: \.element.id) { index, stock in
                if index > 0 { Divider().padding(.leading, 14) }
                Button {
                    withAnimation(.snappy) {
                        selected = index
                        isPicking = false
                    }
                } label: {
                    HStack(spacing: 12) {
                        CellarPlan(plan: stock.plan, size: .list)
                            .frame(width: 59, alignment: .leading)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 7) {
                                Text(stock.name)
                                    .font(.body.weight(.medium))
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                CellarCountTag(count: stock.count)
                            }
                            if !stock.positions.isEmpty { positionRow(stock.positions, compact: true) }
                        }
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.wine)
                            .opacity(index == selected ? 1 : 0)
                            .frame(width: 18)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(index == selected ? .isSelected : [])
            }
        }
        .frame(width: 310)
        .padding(.vertical, 4)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                guard stocks.count > 1, abs(value.translation.width) > abs(value.translation.height) else { return }
                withAnimation(.snappy) {
                    selected = (selected + (value.translation.width < 0 ? 1 : stocks.count - 1)) % stocks.count
                }
            }
    }

    private func accessibilityText(_ stock: CellarStock) -> String {
        let bottles = String(localized: "\(stock.count) bouteilles")
        return ([stock.name, bottles] + stock.positions).joined(separator: ", ")
    }
}

#Preview("Plusieurs caves") {
    CellarStockTile(stocks: [
        CellarStock(id: "bas", name: "Cave du bas", rows: 5, cols: 6, slots: [
            .init(row: 0, col: 0, rowLabel: "A", colLabel: 1), .init(row: 0, col: 4, rowLabel: "A", colLabel: 5),
        ]),
        CellarStock(id: "garage", name: "Garage", rows: 3, cols: 6, slots: [
            .init(row: 0, col: 5, rowLabel: "A", colLabel: 6),
        ]),
        CellarStock(id: "reserve", name: "Grande réserve", rows: 26, cols: 100, slots: [
            .init(row: 2, col: 7, rowLabel: "C", colLabel: 8), .init(row: 2, col: 8, rowLabel: "C", colLabel: 9),
            .init(row: 2, col: 9, rowLabel: "C", colLabel: 10), .init(row: 12, col: 62, rowLabel: "M", colLabel: 63),
            .init(row: 12, col: 63, rowLabel: "M", colLabel: 64), .init(row: 23, col: 91, rowLabel: "X", colLabel: 92),
        ]),
    ])
    .frame(width: 176)
    .fixedSize(horizontal: false, vertical: true)
}

#Preview("Grande réserve") {
    CellarStockTile(stocks: [
        CellarStock(id: "reserve", name: "Grande réserve", rows: 26, cols: 100, slots: [
            .init(row: 2, col: 7, rowLabel: "C", colLabel: 8), .init(row: 2, col: 8, rowLabel: "C", colLabel: 9),
            .init(row: 12, col: 62, rowLabel: "M", colLabel: 63), .init(row: 23, col: 91, rowLabel: "X", colLabel: 92),
        ]),
    ])
    .frame(width: 176)
    .fixedSize(horizontal: false, vertical: true)
}

#Preview("Sans emplacement") {
    CellarStockTile(stocks: [CellarStock(id: "placard", name: "Placard", rows: 1, cols: 1, slots: [], slotless: 3)])
        .frame(width: 176)
        .fixedSize(horizontal: false, vertical: true)
}

#Preview("Sans plan") {
    CellarStockTile(stocks: [CellarStock(id: "c", name: "Cave", rows: 0, cols: 0, slots: [.init(row: 0, col: 0, rowLabel: "A", colLabel: 1)])])
        .frame(width: 176)
        .fixedSize(horizontal: false, vertical: true)
}
