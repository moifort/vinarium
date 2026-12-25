import SwiftUI

/// A cellar drawn small, its bottles lit: dots for a small cellar, zones for a
/// large reserve, a pin when its size is unknown, stacked bottles for a cellar without slots.
/// The whole cellar is always drawn: past the rows or columns its place can hold, its dots
/// shrink to stay inside. Where it pulses, the lit bottles send out three waves when it
/// appears, then rest.
struct CellarPlan: View {
    let plan: CellarStock.Plan
    var size: Size = .tile
    var pulses = false

    enum Size {
        /// Beside its slots on the wine's card, as tall as the card leaves it.
        case tile
        /// In that card's list of cellars.
        case picker
        /// Beside a cellar's name in the cave's search.
        case list
        /// A reserve across the whole card of the cave's search.
        case wide
    }

    var body: some View {
        switch plan {
        case let .dots(rows, cols, lit):
            dots(rows: rows, cols: cols, lit: lit)
        case let .zones(lit):
            zones(lit: lit)
        case .pin:
            Image("place.fill")
                .font(.system(size: size == .list ? 15 : 20))
                .foregroundStyle(Color.winePlanLit)
                .accessibilityHidden(true)
        case .open:
            BottlePile(pitch: pilePitch)
        }
    }

    private var pilePitch: CGFloat {
        switch size {
        case .tile, .wide: 18
        case .picker: 15
        case .list: 9
        }
    }

    /// The place a plan of dots has to fit in, and the most its dots may be apart.
    private var dotSpace: (box: CGSize, step: CGFloat) {
        switch size {
        case .tile, .wide: (CGSize(width: 104, height: 60), 13)
        case .picker: (CGSize(width: 62, height: 46), 10)
        case .list: (CGSize(width: 60, height: 38), 7.5)
        }
    }

    private func dots(rows: Int, cols: Int, lit: Set<Int>) -> some View {
        let (box, widest) = dotSpace
        let ring = size == .tile || size == .wide
        let share: CGFloat = ring ? 10 / 14 : 0.68
        // No gap follows the last dot: without it the plan fills its place to the edge.
        let last = size == .list ? 0 : 1 - share
        let step = min(widest, box.width / (CGFloat(cols) - last), box.height / (CGFloat(rows) - last))
        let dot = step * share
        let gap = step - dot
        let bleed: CGFloat = ring ? 2 : 1
        let width = CGFloat(cols) * dot + CGFloat(max(0, cols - 1)) * gap
        let height = CGFloat(rows) * dot + CGFloat(max(0, rows - 1)) * gap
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

    /// The plan's width, nil across the whole card, then each zone's height, its distance
    /// to the next one across and down, and its corners.
    private var zoneMetrics: (width: CGFloat?, height: CGFloat, across: CGFloat, down: CGFloat, corner: CGFloat) {
        switch size {
        case .tile: (86, 9.6, 2, 3, 2)
        case .picker: (60, 7.2, 1.5, 2.5, 1)
        case .list: (59, 4, 1, 2.5, 1)
        case .wide: (nil, 6, 3, 2.5, 2)
        }
    }

    /// A large reserve, its long rows cut in zones.
    private func zones(lit: Set<Int>) -> some View {
        let cols = CellarStock.zoneCols
        let rows = CellarStock.zoneRows
        let (width, cellHeight, across, down, cornerRadius) = zoneMetrics
        let totalHeight = CGFloat(rows) * cellHeight + CGFloat(rows - 1) * down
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
        .frame(maxWidth: width == nil ? .infinity : nil)
        .frame(width: width, height: totalHeight)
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
        CellarPlan(plan: .zones(lit: [0, 15, 47]))
        CellarPlan(plan: .zones(lit: [0, 15, 47]), size: .wide).frame(width: 148)
        ForEach([CellarPlan.Size.picker, .list], id: \.self) { size in
            HStack(spacing: 20) {
                CellarPlan(plan: .dots(rows: 3, cols: 6, lit: [5]), size: size)
                CellarPlan(plan: .zones(lit: [0, 15, 47]), size: size)
                CellarPlan(plan: .pin, size: size)
                CellarPlan(plan: .open, size: size)
            }
        }
        CellarPlan(plan: .open)
        CellarPlan(plan: .dots(rows: 5, cols: 6, lit: [8]), pulses: true)
    }
    .padding()
}
