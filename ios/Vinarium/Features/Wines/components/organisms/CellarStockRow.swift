import SwiftUI

/// The bottle’s position and time in the cellar. Tapping the tile opens the move sheet.
struct CellarStockRow: View {
    let position: String
    /// VoiceOver also announces the time in the cellar shown in the timeline.
    var status: String?
    /// The cellar's name: its own once named, the default one once the household has several.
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
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 7) {
                    if let grid {
                        SlotDots(grid: grid)
                    } else {
                        Image("place.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(Color.wine)
                            .accessibilityHidden(true)
                    }
                    TileChevron()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Text(cellarName ?? String(localized: "Cave"))
                        .font(.body.weight(.semibold))
                        .tracking(-0.5)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HomeWinePosition(position: position)
                        .fixedSize()
                        .foregroundStyle(Color(light: 0x8B2442, dark: 0xD2D0D5))
                        .accessibilityIdentifier("wine-detail-position")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 19))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: status ?? ""))
        .accessibilityIdentifier("wine-detail-slot")
    }
}

/// The cellar as dots, at most six across and five down: a larger cellar shows the
/// window around the bottle. The bottle's dot is red, ringed off the page.
private struct SlotDots: View {
    let grid: CellarStockRow.Grid

    private static let maxCols = 6
    private static let maxRows = 5
    private static let dot: CGFloat = 10
    private static let gap: CGFloat = 4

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
    VStack(spacing: 10) {
        CellarStockRow(position: "B4", status: "En cave depuis 3 mois", grid: .init(rows: 5, cols: 6, row: 1, col: 3))
        CellarStockRow(position: "K14", status: "En cave depuis 2 ans", cellarName: "Cave du garage", grid: .init(rows: 20, cols: 24, row: 10, col: 13))
        CellarStockRow(position: "A1")
    }
    .frame(width: 177)
    .fixedSize(horizontal: false, vertical: true)
}
