import SwiftUI

/// Where the bottle stands, as one row between hairlines: a small map of the cellar
/// with the bottle's slot lit in wine red, how long it has been there, the cellar's
/// name, then the slot itself in red and a chevron. A tap moves the bottle.
struct CellarStockRow: View {
    let position: String
    /// "En cave depuis 3 mois".
    var status: String?
    /// The cellar's name, once the household has several.
    var cellarName: String?
    /// The cellar's size and the slot in it, 0-based; nil draws a pin instead.
    var grid: Grid?
    var onTap: () -> Void = {}

    struct Grid: Equatable {
        let rows: Int
        let cols: Int
        let row: Int
        let col: Int
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 13) {
                if let grid {
                    SlotDots(grid: grid)
                } else {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 20))
                        .foregroundStyle(Color.wine)
                        .frame(width: 33)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(status ?? String(localized: "En cave"))
                        .font(.system(size: 18, weight: .semibold))
                        .tracking(-0.5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(cellarName ?? String(localized: "Cave"))
                        .font(.system(size: 14.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(position)
                    .font(.system(size: 21, weight: .semibold))
                    .tracking(-0.7)
                    .foregroundStyle(Color.wineInk)
                    .accessibilityIdentifier("wine-detail-position")
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 19)
            .overlay(alignment: .top) { Rectangle().fill(Color(.separator)).frame(height: 1 / 3) }
            .overlay(alignment: .bottom) { Rectangle().fill(Color(.separator)).frame(height: 1 / 3) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wine-detail-slot")
    }
}

/// The cellar as dots, at most six across and five down: a larger cellar shows the
/// window around the bottle. The bottle's dot is red, ringed off the page.
private struct SlotDots: View {
    let grid: CellarStockRow.Grid

    private static let maxCols = 6
    private static let maxRows = 5
    private static let dot: CGFloat = 6
    private static let gap: CGFloat = 3

    var body: some View {
        let cols = min(grid.cols, Self.maxCols)
        let rows = min(grid.rows, Self.maxRows)
        let firstCol = window(start: grid.col, count: cols, total: grid.cols)
        let firstRow = window(start: grid.row, count: rows, total: grid.rows)
        Grid(horizontalSpacing: Self.gap, verticalSpacing: Self.gap) {
            ForEach(0..<rows, id: \.self) { r in
                GridRow {
                    ForEach(0..<cols, id: \.self) { c in
                        let lit = firstRow + r == grid.row && firstCol + c == grid.col
                        Circle()
                            .fill(lit ? Color.wine : Color(.separator))
                            .frame(width: Self.dot, height: Self.dot)
                            .overlay {
                                if lit {
                                    Circle().strokeBorder(Color.wine, lineWidth: 1).padding(-2)
                                }
                            }
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// The first row or column shown, so the slot sits in the window.
    private func window(start: Int, count: Int, total: Int) -> Int {
        guard total > count else { return 0 }
        return min(max(start - count / 2, 0), total - count)
    }
}

#Preview {
    VStack(spacing: 0) {
        CellarStockRow(position: "B4", status: "En cave depuis 3 mois", grid: .init(rows: 5, cols: 6, row: 1, col: 3))
        CellarStockRow(position: "K14", status: "En cave depuis 2 ans", cellarName: "Cave du garage", grid: .init(rows: 20, cols: 24, row: 10, col: 13))
        CellarStockRow(position: "A1")
    }
    .padding(24)
}
