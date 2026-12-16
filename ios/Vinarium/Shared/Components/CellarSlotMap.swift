import SwiftUI

/// A cellar drawn small, one dot per slot, the bottle's own slot white and ringed: where
/// the bottle stands at a glance. A large cellar shrinks its dots to keep the same room.
struct CellarSlotMap: View {
    let rows: Int
    let cols: Int
    /// The lit slot, counted from zero; outside the grid, no dot is lit.
    let row: Int
    let col: Int

    /// The room the map may take beside its words.
    private static let maxWidth: CGFloat = 46
    private static let maxHeight: CGFloat = 29
    /// The distance from one dot's start to the next at full size: a 4 pt dot, a 2 pt gap.
    private static let fullStep: CGFloat = 6

    private var step: CGFloat {
        min(Self.fullStep, Self.maxWidth / CGFloat(max(cols, 1)), Self.maxHeight / CGFloat(max(rows, 1)))
    }

    var body: some View {
        let step = step
        let dot = step * 2 / 3
        Canvas { context, _ in
            for r in 0..<max(rows, 0) {
                for c in 0..<max(cols, 0) where !(r == row && c == col) {
                    let rect = CGRect(x: CGFloat(c) * step, y: CGFloat(r) * step, width: dot, height: dot)
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.38)))
                }
            }
            guard (0..<rows).contains(row), (0..<cols).contains(col) else { return }
            let lit = CGRect(x: CGFloat(col) * step, y: CGFloat(row) * step, width: dot, height: dot)
            context.fill(Path(ellipseIn: lit.insetBy(dx: -2, dy: -2)), with: .color(.white))
            context.fill(Path(ellipseIn: lit.insetBy(dx: -1, dy: -1)), with: .color(Color(hex: 0x962447)))
            context.fill(Path(ellipseIn: lit), with: .color(.white))
        }
        .frame(width: CGFloat(cols) * step - (step - dot), height: CGFloat(rows) * step - (step - dot))
        .padding(2)
        .shadow(color: Color(hex: 0x120C20).opacity(0.6), radius: 1, y: 1)
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 24) {
        CellarSlotMap(rows: 5, cols: 6, row: 1, col: 3)
        CellarSlotMap(rows: 3, cols: 4, row: 0, col: 0)
        CellarSlotMap(rows: 12, cols: 20, row: 6, col: 14)
    }
    .padding(40)
    .background(Color(hex: 0x202C4C))
}
