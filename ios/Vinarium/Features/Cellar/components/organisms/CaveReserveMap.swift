import SwiftUI

/// A wine's card unfolded across the cave in a large reserve: the whole reserve in
/// small, the wine's bottles lit and the run being read framed; the runs to choose
/// from; and the run's neighbourhood slot by slot, each bottle opening its page. The
/// label folds the card back into the grid.
struct CaveReserveMap: View {
    let item: CaveCuveeCard.Item
    let reserve: Reserve
    let width: CGFloat
    var onFold: () -> Void = {}
    var onOpen: (String) -> Void = { _ in }

    @State private var selectedRun = 0

    struct Reserve: Equatable {
        let cellarId: String
        let name: String
        let rows: Int
        let cols: Int
        let bottles: [Bottle]

        struct Bottle: Equatable, Identifiable {
            /// The bottle's own id, the page it opens.
            let id: String
            let row: Int
            let col: Int
            let rowLabel: String
            let colLabel: Int
        }

        /// The bottles, neighbours on a row gathered into one run.
        var runs: [[Bottle]] {
            let groups = CellarStock.runGroups(bottles.map {
                .init(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel)
            })
            return groups.map { run in
                run.compactMap { slot in bottles.first { $0.row == slot.row && $0.col == slot.col } }
            }
        }
    }

    private static let windowRows = 6
    private static let windowCols = 10

    var body: some View {
        let runs = reserve.runs
        let run = runs.isEmpty ? [] : runs[min(selectedRun, runs.count - 1)]
        VStack(spacing: 0) {
            Button(action: onFold) {
                // The label on the left, the name beside it rather than over it.
                let height = (width / 3.1).rounded()
                ZStack(alignment: .leading) {
                    CaveCardArt(artwork: item.artwork, style: item.style, size: CGSize(width: width, height: height))
                    CaveCardCaption(title: item.title, subtitle: item.subtitle, isFavorite: item.isFavorite, isLarge: true)
                        .padding(.leading, 128)
                        .padding(.trailing, 78)
                }
                .frame(width: width, height: height)
                .clipped()
                .overlay(alignment: .topTrailing) {
                    if let price = item.price {
                        PriceTag(content: .price(price), compact: true).padding([.top, .trailing], 11)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Replier"))
            .accessibilityIdentifier("cave-reserve-fold")

            VStack(alignment: .leading, spacing: 14) {
                overview(run: run)
                chips(runs)
                if !run.isEmpty { neighbourhood(run: run) }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemBackground))
        }
        .clipShape(.rect(cornerRadius: 16, style: .continuous))
    }

    // MARK: - The whole reserve

    private func overview(run: [Reserve.Bottle]) -> some View {
        let lit = Set(reserve.bottles.map { $0.row * reserve.cols + $0.col })
        let marks = columnMarks
        return VStack(alignment: .leading, spacing: 4) {
            GeometryReader { proxy in
                let cell = (proxy.size.width - 18) / CGFloat(max(reserve.cols, 1))
                ForEach(marks, id: \.self) { col in
                    Text(verbatim: "\(col)")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .position(x: 18 + (CGFloat(col) - 0.5) * cell, y: 6)
                }
            }
            .frame(height: 12)
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(rowMarks, id: \.self) { row in
                        Text(verbatim: rowLabel(row))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                        if row != rowMarks.last { Spacer(minLength: 0) }
                    }
                }
                .frame(width: 18)
                Canvas { context, size in
                    let cell = size.width / CGFloat(max(reserve.cols, 1))
                    let dot = max(1.2, cell * 0.62)
                    for row in 0..<reserve.rows {
                        for col in 0..<reserve.cols {
                            let rect = CGRect(
                                x: CGFloat(col) * cell + (cell - dot) / 2,
                                y: CGFloat(row) * cell + (cell - dot) / 2,
                                width: dot, height: dot
                            )
                            let on = lit.contains(row * reserve.cols + col)
                            context.fill(
                                Path(on ? rect.insetBy(dx: -dot * 0.4, dy: -dot * 0.4) : rect),
                                with: on ? .color(.winePlanLit) : .color(.planSlot)
                            )
                        }
                    }
                    if let first = run.first, let last = run.last {
                        let frame = CGRect(
                            x: CGFloat(first.col) * cell, y: CGFloat(first.row) * cell,
                            width: CGFloat(last.col - first.col + 1) * cell, height: cell
                        ).insetBy(dx: -max(6, cell * 2), dy: -max(5, cell * 1.6))
                        let shape = Path(roundedRect: frame, cornerRadius: 5)
                        context.fill(shape, with: .color(.winePlanLit.opacity(0.12)))
                        context.stroke(shape, with: .color(.winePlanLit), lineWidth: 1.2)
                    }
                }
                .aspectRatio(CGFloat(max(reserve.cols, 1)) / CGFloat(max(reserve.rows, 1)), contentMode: .fit)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(reserve.name))
        .accessibilityValue(Text(verbatim: reserve.runs.map(runText).joined(separator: ", ")))
    }

    private var columnMarks: [Int] {
        let step = reserve.cols > 50 ? 20 : reserve.cols > 20 ? 10 : 5
        return [1] + stride(from: step, through: reserve.cols, by: step).filter { $0 > 1 }
    }

    private var rowMarks: [Int] {
        reserve.rows > 2 ? [0, (reserve.rows - 1) / 2, reserve.rows - 1] : Array(0..<reserve.rows)
    }

    private func rowLabel(_ row: Int) -> String {
        reserve.bottles.first { $0.row == row }?.rowLabel ?? String(UnicodeScalar(UInt8(65 + min(row, 25))))
    }

    // MARK: - The runs

    private func chips(_ runs: [[Reserve.Bottle]]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(runs.enumerated()), id: \.offset) { index, run in
                    let selected = index == min(selectedRun, runs.count - 1)
                    Button {
                        withAnimation(.snappy) { selectedRun = index }
                    } label: {
                        Text(verbatim: runText(run))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(selected ? .white : .primary)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 36)
                            .background(
                                selected ? AnyShapeStyle(Color.wine) : AnyShapeStyle(Color(.systemBackground)),
                                in: .capsule
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private func runText(_ run: [Reserve.Bottle]) -> String {
        CellarStock.runLabel(run.map { .init(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) })
    }

    // MARK: - The run's neighbourhood

    private func neighbourhood(run: [Reserve.Bottle]) -> some View {
        let rows = min(Self.windowRows, reserve.rows)
        let cols = min(Self.windowCols, reserve.cols)
        let first = run[0]
        let span = run.count
        let firstRow = window(center: first.row, count: rows, total: reserve.rows)
        let firstCol = window(center: first.col + (span - 1) / 2, count: cols, total: reserve.cols)
        let runCols = Set(run.map(\.col))
        let mine = Dictionary(
            reserve.bottles.map { ($0.row * reserve.cols + $0.col, $0) }, uniquingKeysWith: { first, _ in first }
        )
        return Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                Color.clear.frame(width: 14, height: 1)
                ForEach(0..<cols, id: \.self) { offset in
                    let col = firstCol + offset
                    Text(verbatim: "\(col + 1)")
                        .font(.system(size: 11, weight: runCols.contains(col) ? .bold : .regular).monospacedDigit())
                        .foregroundStyle(runCols.contains(col) ? AnyShapeStyle(Color.winePlanLit) : AnyShapeStyle(.secondary))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            ForEach(0..<rows, id: \.self) { rowOffset in
                let row = firstRow + rowOffset
                GridRow {
                    Text(verbatim: rowLabel(row))
                        .font(.system(size: 11, weight: row == first.row ? .bold : .medium))
                        .foregroundStyle(row == first.row ? AnyShapeStyle(Color.winePlanLit) : AnyShapeStyle(.secondary))
                    ForEach(0..<cols, id: \.self) { colOffset in
                        let col = firstCol + colOffset
                        slot(mine[row * reserve.cols + col], inRun: row == first.row && runCols.contains(col))
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground), in: .rect(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func slot(_ bottle: Reserve.Bottle?, inRun: Bool) -> some View {
        if let bottle {
            Button { onOpen(bottle.id) } label: {
                Circle()
                    .fill(Color.winePlanLit)
                    .overlay {
                        if inRun { Circle().strokeBorder(Color.winePlanLit, lineWidth: 1.2).padding(-3) }
                    }
                    .frame(width: 18, height: 18)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Position \("\(bottle.rowLabel)\(bottle.colLabel)")"))
            .accessibilityIdentifier("cave-reserve-bottle-\(bottle.id)")
        } else {
            Circle()
                .fill(Color.planSlot)
                .frame(width: 18, height: 18)
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
        }
    }

    /// The first row or column shown, so `center` sits in the window.
    private func window(center: Int, count: Int, total: Int) -> Int {
        guard total > count else { return 0 }
        return min(max(center - count / 2, 0), total - count)
    }
}

#Preview {
    let item = CaveCuveeCard.Item.previews[0]
    ScrollView {
        CaveReserveMap(
            item: item,
            reserve: .init(cellarId: "reserve", name: "Grande réserve", rows: 26, cols: 100, bottles: item.slots
                .filter { $0.cellarId == "reserve" }
                .map { .init(id: $0.beverageId, row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) }),
            width: 353
        )
        .padding(20)
    }
}
