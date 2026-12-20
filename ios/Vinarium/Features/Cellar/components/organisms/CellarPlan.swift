import SwiftUI

/// A cellar drawn small, its bottles lit: dots for a small cellar, zones for a
/// large reserve, a pin when its size is unknown. Large on a tile, small in a
/// list of cellars.
struct CellarPlan: View {
    let plan: CellarStock.Plan
    var size: Size = .tile

    enum Size { case tile, list }

    var body: some View {
        switch plan {
        case let .dots(rows, cols, lit):
            dots(rows: rows, cols: cols, lit: lit)
        case let .zones(lit):
            zones(lit: lit)
        case .pin:
            Image("place.fill")
                .font(.system(size: size == .tile ? 20 : 15))
                .foregroundStyle(Color.wine)
                .accessibilityHidden(true)
        }
    }

    private func dots(rows: Int, cols: Int, lit: Set<Int>) -> some View {
        let dot: CGFloat = size == .tile ? 10 : 6
        let gap: CGFloat = size == .tile ? 4 : 3
        return Grid(horizontalSpacing: gap, verticalSpacing: gap) {
            ForEach(0..<rows, id: \.self) { row in
                GridRow {
                    ForEach(0..<cols, id: \.self) { col in
                        let on = lit.contains(row * cols + col)
                        Circle()
                            .fill(on ? Color.wine : Color(.separator))
                            .frame(width: dot, height: dot)
                            .overlay {
                                if on && size == .tile {
                                    Circle().strokeBorder(Color.wine, lineWidth: 1).padding(-2)
                                }
                            }
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// Rectangles wider than tall, so the reserve's long rows read as rows.
    private func zones(lit: Set<Int>) -> some View {
        let cols = CellarStock.zoneCols
        let height: CGFloat = size == .tile ? 6 : 4
        let across: CGFloat = size == .tile ? 3 : 1
        let down: CGFloat = 2.5
        return Grid(horizontalSpacing: across, verticalSpacing: down) {
            ForEach(0..<CellarStock.zoneRows, id: \.self) { row in
                GridRow {
                    ForEach(0..<cols, id: \.self) { col in
                        RoundedRectangle(cornerRadius: size == .tile ? 2 : 1)
                            .fill(lit.contains(row * cols + col) ? AnyShapeStyle(Color.wine) : AnyShapeStyle(.primary.opacity(0.14)))
                            .frame(maxWidth: size == .tile ? .infinity : 5)
                            .frame(height: height)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 20) {
        CellarPlan(plan: .dots(rows: 5, cols: 6, lit: [0, 4]))
        CellarPlan(plan: .zones(lit: [0, 15, 47])).frame(width: 148)
        HStack(spacing: 20) {
            CellarPlan(plan: .dots(rows: 3, cols: 6, lit: [5]), size: .list)
            CellarPlan(plan: .zones(lit: [0, 15, 47]), size: .list)
            CellarPlan(plan: .pin, size: .list)
        }
    }
    .padding()
}
