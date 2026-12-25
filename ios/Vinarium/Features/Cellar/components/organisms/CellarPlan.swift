import SwiftUI

/// A cellar drawn small, its bottles lit: dots for a small cellar, zones for a
/// large reserve, a pin when its size is unknown, stacked bottles for a cellar without slots.
/// Large on a tile, small beside a cellar's name. The whole cellar is always drawn: past
/// six columns or five rows its dots shrink to hold in the same place. On a tile the lit
/// bottles send out three waves when it appears, then rest.
struct CellarPlan: View {
    let plan: CellarStock.Plan
    var size: Size = .tile
    var pulses = false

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
                .foregroundStyle(Color.winePlanLit)
                .accessibilityHidden(true)
        case .open:
            BottlePile(pitch: size == .tile ? 18 : 9)
        }
    }

    private func dots(rows: Int, cols: Int, lit: Set<Int>) -> some View {
        let box = size == .tile ? CGSize(width: 146, height: 52) : CGSize(width: 60, height: 38)
        let step = min(size == .tile ? 13 : 7.5, box.width / CGFloat(cols), box.height / CGFloat(rows))
        let dot = step * (size == .tile ? 10 / 14 : 0.68)
        let gap = step - dot
        let bleed: CGFloat = size == .tile ? 2 : 1
        let width = CGFloat(cols) * dot + CGFloat(max(0, cols - 1)) * gap
        let height = CGFloat(rows) * dot + CGFloat(max(0, rows - 1)) * gap
        let ring = size == .tile
        return Canvas { context, _ in
            for row in 0..<rows {
                let y = bleed + CGFloat(row) * step
                for col in 0..<cols {
                    let x = bleed + CGFloat(col) * step
                    let rect = CGRect(x: x, y: y, width: dot, height: dot)
                    let on = lit.contains(row * cols + col)
                    // Without a ring, a lit dot stands out by its size.
                    let swell = on && !ring ? -dot * 0.12 : 0
                    context.fill(
                        Path(ellipseIn: rect.insetBy(dx: swell, dy: swell)),
                        with: .color(on ? .winePlanLit : .planSlot)
                    )
                    if on && ring {
                        // Matches `.strokeBorder(..., lineWidth: 1).padding(-2)` around the dot.
                        let ringRect = rect.insetBy(dx: -step * 1.5 / 14, dy: -step * 1.5 / 14)
                        context.stroke(Path(ellipseIn: ringRect), with: .color(.winePlanLit), lineWidth: 1)
                    }
                }
            }
        }
        .frame(width: width + bleed * 2, height: height + bleed * 2)
        .background {
            if pulses {
                SlotPulse(slots: lit.map { index in
                    CGRect(
                        x: bleed + CGFloat(index % cols) * (dot + gap), y: bleed + CGFloat(index / cols) * (dot + gap),
                        width: dot, height: dot
                    )
                }, cornerRadius: dot / 2, reach: CGSize(width: step * 8 / 14, height: step * 8 / 14))
            }
        }
        .padding(-bleed)
        .accessibilityHidden(true)
    }

    /// Rectangles wider than tall, so the reserve's long rows read as rows.
    private func zones(lit: Set<Int>) -> some View {
        let cols = CellarStock.zoneCols
        let rows = CellarStock.zoneRows
        let cellHeight: CGFloat = size == .tile ? 6 : 4
        let across: CGFloat = size == .tile ? 3 : 1
        let down: CGFloat = 2.5
        let cornerRadius: CGFloat = size == .tile ? 2 : 1
        let totalHeight = CGFloat(rows) * cellHeight + CGFloat(rows - 1) * down
        let fixedWidth: CGFloat? = size == .tile ? nil : CGFloat(cols) * 5 + CGFloat(cols - 1) * across
        return Canvas { context, canvasSize in
            let cellWidth = (canvasSize.width - CGFloat(cols - 1) * across) / CGFloat(cols)
            guard cellWidth > 0 else { return }
            let xStep = cellWidth + across
            let yStep = cellHeight + down
            for row in 0..<rows {
                let y = CGFloat(row) * yStep
                for col in 0..<cols {
                    let rect = CGRect(x: CGFloat(col) * xStep, y: y, width: cellWidth, height: cellHeight)
                    let on = lit.contains(row * cols + col)
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: cornerRadius),
                        with: .color(on ? .winePlanLit : .planSlot)
                    )
                }
            }
        }
        .frame(maxWidth: fixedWidth == nil ? .infinity : nil)
        .frame(width: fixedWidth, height: totalHeight)
        .background {
            if pulses {
                GeometryReader { proxy in
                    let cellWidth = (proxy.size.width - CGFloat(cols - 1) * across) / CGFloat(cols)
                    SlotPulse(slots: lit.map { index in
                        CGRect(
                            x: CGFloat(index % cols) * (cellWidth + across), y: CGFloat(index / cols) * (cellHeight + down),
                            width: cellWidth, height: cellHeight
                        )
                    }, cornerRadius: cornerRadius, reach: CGSize(width: 3, height: 3))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 20) {
        CellarPlan(plan: .dots(rows: 5, cols: 6, lit: [0, 4]))
        CellarPlan(plan: .dots(rows: 10, cols: 12, lit: [31, 52, 87]))
        CellarPlan(plan: .zones(lit: [0, 15, 47])).frame(width: 148)
        HStack(spacing: 20) {
            CellarPlan(plan: .dots(rows: 3, cols: 6, lit: [5]), size: .list)
            CellarPlan(plan: .zones(lit: [0, 15, 47]), size: .list)
            CellarPlan(plan: .pin, size: .list)
            CellarPlan(plan: .open, size: .list)
        }
        CellarPlan(plan: .open)
        CellarPlan(plan: .dots(rows: 5, cols: 6, lit: [8]), pulses: true)
    }
    .padding()
}
