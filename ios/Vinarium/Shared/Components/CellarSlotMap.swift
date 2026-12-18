import SwiftUI

/// A cellar drawn small, one dot per slot, the bottle's own slot lit and ringed: where
/// the bottle stands at a glance. A large cellar shrinks its dots to keep the same room.
struct CellarSlotMap: View {
    let rows: Int
    let cols: Int
    /// The lit slot, counted from zero; outside the grid, no dot is lit.
    let row: Int
    let col: Int
    var style: Style = .picture

    enum Style {
        /// White over a picture, the lit slot white in a wine ring.
        case picture
        /// Finer, in the ink of the words it sits beside: the other slots faint, the lit
        /// one wine in a white ring by day, white in a wine ring at night.
        case line(ink: Color, dark: Bool, height: CGFloat)
    }

    /// The room the map may take beside its words.
    private static let maxWidth: CGFloat = 46
    private static let maxHeight: CGFloat = 29
    /// The distance from one dot's start to the next at full size: a 4 pt dot, a 2 pt gap.
    private static let fullStep: CGFloat = 6

    /// Keep the grid square until it reaches the space reserved beside the text.
    /// Wide cellars keep every column and spread their rows over the available height.
    private var grid: (step: CGFloat, dot: CGFloat, height: CGFloat) {
        switch style {
        case .picture:
            let step = min(Self.fullStep, Self.maxWidth / CGFloat(max(cols, 1)), Self.maxHeight / CGFloat(max(rows, 1)))
            return (step, step * 2 / 3, (CGFloat(rows) - 1 / 3) * step)
        case let .line(_, _, height):
            let step = min(12, 66 / (CGFloat(cols) - 0.4), height / (CGFloat(rows) - 0.4))
            return (step, step * 0.6, height)
        }
    }

    /// The other slots, then the lit one from its outer ring in.
    private var colours: (other: Color, outer: Color, ring: Color, lit: Color) {
        let wine = Color(hex: 0x962447)
        switch style {
        case .picture:
            return (.white.opacity(0.38), .white, wine, .white)
        case let .line(ink, dark, _):
            let deep = Color(hex: 0x921D43)
            return dark ? (ink.opacity(0.35), .white, wine, .white) : (ink.opacity(0.35), deep, .white, deep)
        }
    }

    private var casts: Bool {
        if case let .line(_, dark, _) = style { return dark }
        return true
    }

    var body: some View {
        let (step, dot, height) = grid
        let rowStep = (height - dot) / CGFloat(max(rows - 1, 1))
        let colours = colours
        // Keep the entire ring inside the canvas, including on the outermost slots.
        let rim: CGFloat = 2
        Canvas { context, _ in
            context.translateBy(x: rim, y: rim + (rows == 1 ? (height - dot) / 2 : 0))
            for r in 0..<max(rows, 0) {
                for c in 0..<max(cols, 0) where !(r == row && c == col) {
                    let rect = CGRect(x: CGFloat(c) * step, y: CGFloat(r) * rowStep, width: dot, height: dot)
                    context.fill(Path(ellipseIn: rect), with: .color(colours.other))
                }
            }
            guard (0..<rows).contains(row), (0..<cols).contains(col) else { return }
            let lit = CGRect(x: CGFloat(col) * step, y: CGFloat(row) * rowStep, width: dot, height: dot)
            context.fill(Path(ellipseIn: lit.insetBy(dx: -rim, dy: -rim)), with: .color(colours.outer))
            context.fill(Path(ellipseIn: lit.insetBy(dx: -1, dy: -1)), with: .color(colours.ring))
            context.fill(Path(ellipseIn: lit), with: .color(colours.lit))
        }
        .frame(
            width: CGFloat(cols - 1) * step + dot + 2 * rim,
            height: height + 2 * rim
        )
        .padding(.vertical, -rim)
        .shadow(color: Color(hex: 0x120C20).opacity(casts ? 0.6 : 0), radius: 1, y: 1)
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

#Preview("Beside the words") {
    VStack(spacing: 24) {
        CellarSlotMap(rows: 5, cols: 6, row: 1, col: 3, style: .line(ink: Color(hex: 0x421B2A), dark: false, height: 42))
            .padding(20)
            .background(Color(hex: 0xC0D1E8))
        CellarSlotMap(rows: 6, cols: 8, row: 0, col: 4, style: .line(ink: .white, dark: true, height: 42))
            .padding(20)
            .background(Color(hex: 0x1B203A))
    }
}
