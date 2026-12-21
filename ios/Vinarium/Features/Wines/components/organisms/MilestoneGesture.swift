import SwiftUI

/// The gesture a disc of the history plays for its step, drawn piece by piece on the
/// disc's 38 pt square (origin at its centre, one unit a point) so each piece moves on
/// its own: a bottle slides into the bag for a purchase, the arrow drops into the tray
/// for an entry, the two arrows slide past each other for a move, the arrow springs out
/// of the tray for an exit, the gift's lid lets a heart out, a bottle lights up in its
/// cellar rack for today.
/// `frame(at:)` draws the gesture `ms` milliseconds in; at rest the disc shows its plain
/// symbol. Pure.
enum MilestoneGesture {
    case purchase, entry, move, exit, gift, today

    init?(symbol: String) {
        switch symbol {
        case "bag": self = .purchase
        case "tray.and.arrow.down": self = .entry
        case "arrow.left.arrow.right": self = .move
        case "tray.and.arrow.up": self = .exit
        case "gift": self = .gift
        case "wine.cellar": self = .today
        default: return nil
        }
    }

    /// In milliseconds.
    var duration: Double {
        switch self {
        case .purchase: 900
        case .entry: 760
        case .move: 820
        case .exit: 780
        case .gift: 1020
        case .today: 880
        }
    }

    @MainActor @ViewBuilder func frame(at ms: Double) -> some View {
        let t = Timing(ms: ms)
        ZStack {
            switch self {
            case .purchase: purchase(t)
            case .entry: entry(t)
            case .move: move(t)
            case .exit: exit(t)
            case .gift: gift(t)
            case .today: today(t)
            }
        }
        .frame(width: 38, height: 38)
    }

    // MARK: - Gestures

    /// A bottle slides into the bag; the handle tightens under its weight.
    @MainActor @ViewBuilder private func purchase(_ t: Timing) -> some View {
        let prep = t.ease(0, 180) - t.ease(275, 500)
        let drop = t.fall(215, 500)
        let sink = t.rise(490, 560) - t.ease(560, 735)
        let recoil = t.pulse(590, 714, 714, 900)
        let bag = Pose(y: 1.35 * sink - 0.55 * recoil, sx: 1 + 0.065 * prep + 0.065 * sink, sy: 1 - 0.08 * sink + 0.045 * recoil)
        let handle = Pose(sx: 1 + 0.26 * prep, sy: 1 - 0.65 * prep + 0.22 * sink - 0.08 * recoil, pivot: CGPoint(x: 0, y: -2.6))
        Glyphs.handle.outline.posed(handle).posed(bag)
            .opacity(1 - 0.72 * prep)
        Glyphs.bottle.solid
            .posed(Pose(
                x: 4.8 * (1 - drop) - 1.5 * t.ease(0, 205),
                y: -9.3 - 1.4 * t.ease(0, 205) + 14.4 * drop,
                angle: 26 - 9 * t.ease(0, 220) - 18 * drop,
                sx: 0.62 + 0.38 * t.ease(0, 175)
            ))
            // The bottle disappears at the bag's mouth.
            .mask(alignment: .top) { Rectangle().frame(height: 16.35) }
            .opacity(t.pulse(15, 145, 440, 488))
        Glyphs.bag.outline.posed(bag)
    }

    /// The arrow rises, then drops into the tray, which takes the blow.
    @MainActor @ViewBuilder private func entry(_ t: Timing) -> some View {
        let lift = t.ease(0, 205)
        let hit = t.fall(205, 381)
        let catchUp = t.rise(381, 449) - t.ease(449, 606)
        let bob = t.pulse(470, 610, 610, 760)
        let y = 1.42 * catchUp - 0.31 * bob
        Glyphs.tray.outline.posed(Pose(y: y, sx: 1 + 0.08 * catchUp, sy: 1 - 0.1 * catchUp))
        Glyphs.arrowDown.outline.posed(Pose(
            y: -5.7 * lift + 5.7 * hit + y + 0.48 * catchUp - 0.61 * bob,
            sy: 1 + 0.13 * t.pulse(210, 345, 345, 420) - 0.16 * catchUp
        ))
        let spread = 0.85 + 0.3 * t.rise(380, 580)
        Glyphs.ticks.outline.posed(Pose(y: y, sx: spread, sy: spread))
            .opacity(t.pulse(380, 416, 436, 576))
    }

    /// The two arrows slide each its own way, the lower one a little later.
    @MainActor @ViewBuilder private func move(_ t: Timing) -> some View {
        let right = Slide(t: t, direction: 1)
        let left = Slide(t: Timing(ms: t.ms - 70), direction: -1)
        Glyphs.arrow.outline.posed(right.arrow)
        Glyphs.arrow.outline.posed(left.arrow)
        Glyphs.trail.outline.posed(right.trail).opacity(right.trailOpacity)
        Glyphs.trail.outline.posed(left.trail).opacity(left.trailOpacity)
    }

    private struct Slide {
        let arrow: Pose
        let trail: Pose
        let trailOpacity: Double

        init(t: Timing, direction: Double) {
            let x = -3.9 * t.ease(0, 147) + 9.3 * t.ease(147, 375) - 5.83 * t.ease(375, 650) + 0.43 * t.ease(650, 750)
            let width = 1 + 0.18 * t.pulse(135, 259, 259, 417) - 0.11 * t.pulse(320, 400, 400, 560)
            let y = -direction * (3.7 + 1.23 * t.pulse(45, 158, 324, 475))
            let angle = direction == 1 ? 0.0 : 180
            arrow = Pose(x: direction * x, y: y, angle: angle, sx: width)
            trail = Pose(x: direction * (x - 7.2 * width - 3.4), y: y, angle: angle)
            trailOpacity = t.pulse(252, 304, 334, 437)
        }
    }

    /// The arrow crouches into the tray, then springs up and comes back.
    @MainActor @ViewBuilder private func exit(_ t: Timing) -> some View {
        let prep = t.pulse(0, 163, 163, 306)
        let up = t.rise(163, 380) - t.ease(403, 680)
        let recoil = t.rise(170, 272) - t.ease(272, 490)
        let settle = t.pulse(564, 670, 670, 780)
        Glyphs.tray.outline.posed(Pose(
            y: 0.95 * prep + 1.35 * recoil - 0.32 * t.pulse(321, 462, 462, 635),
            sx: 1 + 0.07 * prep,
            sy: 1 - 0.14 * prep
        ))
        Glyphs.arrowUp.outline.posed(Pose(
            y: 1.65 * prep - 6.6 * up + 0.5 * settle,
            sy: 1 - 0.14 * prep + 0.13 * t.pulse(164, 258, 258, 413)
        ))
        Glyphs.streaks.outline.posed(Pose(y: -3.15 * t.ease(196, 440)))
            .opacity(t.pulse(237, 290, 300, 416))
    }

    /// The lid swings open, a heart escapes, the lid clicks shut.
    @MainActor @ViewBuilder private func gift(_ t: Timing) -> some View {
        let dip = t.pulse(0, 132, 132, 256)
        let open = t.rise(147, 415) - t.ease(559, 836)
        let click = t.rise(828, 870) - t.ease(870, 1020)
        let heart = t.rise(270, 627)
        let box = Pose(sx: 1 + 0.055 * dip + 0.03 * click, sy: 1 - 0.13 * dip - 0.08 * click, pivot: CGPoint(x: 0, y: 7))
        Glyphs.giftBox.outline.posed(box)
        let size = 0.16 + 0.9 * t.rise(270, 492) - 0.34 * t.ease(578, 780)
        Glyphs.heart.solid
            .posed(Pose(
                x: 5.88 * heart,
                y: -1.7 - 5.65 * heart - 4.1 * t.ease(577, 810),
                angle: -12 + 19 * heart,
                sx: size,
                sy: size
            ))
            .opacity(t.pulse(280, 395, 535, 667))
        Glyphs.giftLid.outline
            .posed(Pose(x: -0.9 * open, y: -0.95 * open, angle: -60 * open, pivot: CGPoint(x: -6.9, y: -0.35)))
            .posed(box)
    }

    /// The bottle's niche lights up inside the 2×3 cellar rack while its neighbours soften.
    @MainActor @ViewBuilder private func today(_ t: Timing) -> some View {
        let breath = t.pulse(0, 260, 440, 820)
        let focus = t.pulse(60, 240, 500, 820)
        let pop = t.rise(140, 310) - t.ease(310, 620)
        let settle = t.pulse(560, 680, 680, 880)
        let ring = 1 - pow(1 - t.phase(180, 740), 2)
        let ringOpacity = t.pulse(180, 250, 360, 740)
        let spotlight = CGPoint(x: 2.1, y: 0)
        let others: [CGPoint] = [
            CGPoint(x: -2.1, y: -4.95),
            CGPoint(x: 2.1, y: -4.95),
            CGPoint(x: -2.1, y: 0),
            CGPoint(x: -2.1, y: 4.95),
            CGPoint(x: 2.1, y: 4.95),
        ]

        ZStack {
            RoundedRectangle(cornerRadius: 2.0, style: .continuous)
                .stroke(style: StrokeStyle(lineWidth: 1.55, lineCap: .round, lineJoin: .round))
                .frame(width: 11.0, height: 15.2)
            Glyphs.cellarShelves
                .stroke(style: StrokeStyle(lineWidth: 1.15, lineCap: .round, lineJoin: .round))
                .frame(width: 38, height: 38)
            ForEach(Array(others.enumerated()), id: \.offset) { _, point in
                Circle()
                    .frame(width: 2.15, height: 2.15)
                    .offset(x: point.x, y: point.y)
                    .opacity(1 - 0.55 * focus)
            }
            Circle()
                .stroke(lineWidth: 1.0)
                .frame(width: 2.2 + 4.4 * ring, height: 2.2 + 4.4 * ring)
                .offset(x: spotlight.x, y: spotlight.y)
                .opacity(ringOpacity)
            Circle()
                .frame(width: 2.15, height: 2.15)
                .scaleEffect(1 + 0.36 * pop - 0.08 * settle)
                .offset(x: spotlight.x, y: spotlight.y)
        }
        .frame(width: 38, height: 38)
        .posed(Pose(sx: 1 + 0.045 * breath, sy: 1 + 0.045 * breath))
    }
}

// MARK: - Timing

/// The easing curves of the gestures, read at `ms`.
private struct Timing {
    let ms: Double

    func phase(_ start: Double, _ end: Double) -> Double {
        min(1, max(0, (ms - start) / (end - start)))
    }

    func ease(_ start: Double, _ end: Double) -> Double {
        let t = phase(start, end)
        return t * t * (3 - 2 * t)
    }

    func rise(_ start: Double, _ end: Double) -> Double {
        1 - pow(1 - phase(start, end), 3)
    }

    func fall(_ start: Double, _ end: Double) -> Double {
        pow(phase(start, end), 2)
    }

    /// Up from `a` to `b`, back down from `c` to `d`.
    func pulse(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
        ease(a, b) - ease(c, d)
    }
}

// MARK: - Pose

/// Scale, then rotate, both about `pivot`, then move: an SVG `translate rotate scale`.
private struct Pose {
    var x = 0.0
    var y = 0.0
    var angle = 0.0
    var sx = 1.0
    var sy = 1.0
    var pivot = CGPoint.zero
}

private extension View {
    func posed(_ pose: Pose) -> some View {
        let anchor = UnitPoint(x: (19 + pose.pivot.x) / 38, y: (19 + pose.pivot.y) / 38)
        return scaleEffect(x: pose.sx, y: pose.sy, anchor: anchor)
            .rotationEffect(.degrees(pose.angle), anchor: anchor)
            .offset(x: pose.x, y: pose.y)
    }
}

// MARK: - Glyphs

/// The pieces, traced on the symbols' grid from the validated mockup.
private enum Glyphs {
    static let tray = Glyph("M-7.5 2.3 -6 -1.25Q-5.72 -1.9 -5.1 -1.9H-4.95 M4.95 -1.9H5.1Q5.72 -1.9 6 -1.25L7.5 2.3M-7.5 2.3H-3Q-2.6 2.3 -2.4 2.8L-2 3.55H2L2.4 2.8Q2.6 2.3 3 2.3H7.5V5.65Q7.5 7 6.15 7H-6.15Q-7.5 7 -7.5 5.65Z")
    static let arrowDown = Glyph("M0 -8V.75M-3 -2.25 0 .75 3 -2.25")
    static let arrowUp = Glyph("M0 .45V-8M-3 -5 0 -8 3 -5")
    static let ticks = Glyph("M-9.2 .1l-2.4 -1.55M9.2 .1l2.4 -1.55")
    static let streaks = Glyph("M-2.65 -2.6v-2.35M2.65 -2.6v-2.35")
    static let arrow = Glyph("M-7.2 0H7.2M4.15 -3.05 7.2 0 4.15 3.05")
    static let trail = Glyph("M0 0h-3.1")
    static let handle = Glyph("M-3.1 -2.6V-4.4C-3.1 -6.112 -1.712 -7.5 0 -7.5C1.712 -7.5 3.1 -6.112 3.1 -4.4V-2.6")
    static let bag = Glyph("M-5.15 -2.6H5.15Q6.12 -2.6 6.2 -1.68L6.9 5.9Q7 7.2 5.68 7.2H-5.68Q-7 7.2 -6.9 5.9L-6.2 -1.68Q-6.12 -2.6 -5.15 -2.6Z")
    static let bottle = Glyph("M-1.1 -6H1.1V-2.8Q1.1 -2 1.9 -1.4Q2.65 -.9 2.65 .55V5.2Q2.65 6 1.85 6H-1.85Q-2.65 6 -2.65 5.2V.55Q-2.65 -.9 -1.9 -1.4Q-1.1 -2 -1.1 -2.8Z M-1.75 .7H1.75V3.7H-1.75Z")
    static let giftBox = Glyph("M-5.95 -.35H5.95M-5.95 -.35V5.8Q-5.95 7 -4.7 7H4.7Q5.95 7 5.95 5.8V-.35M0 -.35V7")
    static let giftLid = Glyph("M-6.3 -.35Q-7.1 -.35 -7.1 -1.15V-2.82Q-7.1 -3.65 -6.3 -3.65H6.3Q7.1 -3.65 7.1 -2.82V-1.15Q7.1 -.35 6.3 -.35ZM0 -.35V-3.65M0 -3.65C-1 -8.7 -6.6 -8.15 -4.25 -4.95Q-3.35 -3.65 0 -3.65C1 -8.7 6.6 -8.15 4.25 -4.95Q3.35 -3.65 0 -3.65")
    static let heart = Glyph("M0 3.65C-1 2.95 -4 .7 -4 -1.55C-4 -3.85 -1.25 -4.35 0 -2.5C1.25 -4.35 4 -3.85 4 -1.55C4 .7 1 2.95 0 3.65Z")
    static let cellarShelves = Glyph("M-5.2 -2.53H5.2M-5.2 2.53H5.2")
}

/// An SVG path (M, L, H, V, Q, C, Z and their relative forms) centred on the disc.
private struct Glyph: Shape {
    private let commands: Path

    init(_ data: String) {
        commands = Self.parse(data)
    }

    func path(in rect: CGRect) -> Path {
        commands.offsetBy(dx: rect.midX, dy: rect.midY)
    }

    /// Stroked like the symbols at their semibold weight, on the disc's square.
    var outline: some View {
        stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            .frame(width: 38, height: 38)
    }

    var solid: some View {
        fill(style: FillStyle(eoFill: true))
            .frame(width: 38, height: 38)
    }

    private static func parse(_ data: String) -> Path {
        var tokens: [String] = []
        var number = ""
        func flush() {
            if !number.isEmpty { tokens.append(number) }
            number = ""
        }
        for character in data {
            if character.isLetter {
                flush()
                tokens.append(String(character))
            } else if character == "-" {
                flush()
                number = "-"
            } else if character == "." {
                if number.contains(".") { flush() }
                number.append(character)
            } else if character.isNumber {
                number.append(character)
            } else {
                flush()
            }
        }
        flush()

        var path = Path()
        var index = 0
        var command: Character = "M"
        var current = CGPoint.zero
        var start = CGPoint.zero
        func next() -> CGFloat {
            defer { index += 1 }
            return CGFloat(Double(tokens[index]) ?? 0)
        }
        func point(relative: Bool) -> CGPoint {
            let x = next(), y = next()
            return relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
        }
        while index < tokens.count {
            if let letter = tokens[index].first, letter.isLetter {
                command = letter
                index += 1
            }
            let relative = command.isLowercase
            switch command.uppercased() {
            case "M":
                current = point(relative: relative)
                start = current
                path.move(to: current)
                // Pairs after a move are lines.
                command = relative ? "l" : "L"
            case "L":
                current = point(relative: relative)
                path.addLine(to: current)
            case "H":
                let x = next()
                current = CGPoint(x: relative ? current.x + x : x, y: current.y)
                path.addLine(to: current)
            case "V":
                let y = next()
                current = CGPoint(x: current.x, y: relative ? current.y + y : y)
                path.addLine(to: current)
            case "Q":
                let control = point(relative: relative)
                current = point(relative: relative)
                path.addQuadCurve(to: current, control: control)
            case "C":
                let first = point(relative: relative)
                let second = point(relative: relative)
                current = point(relative: relative)
                path.addCurve(to: current, control1: first, control2: second)
            default:
                path.closeSubpath()
                current = start
            }
        }
        return path
    }
}

#Preview("Gestures") {
    @Previewable @State var replay = 0
    ScrollView {
        HStack(spacing: 14) {
            ForEach(["bag", "tray.and.arrow.down", "arrow.left.arrow.right", "tray.and.arrow.up", "gift", "wine.cellar"], id: \.self) { symbol in
                MilestoneSymbol(
                    image: UIImage(systemName: symbol) == nil ? Image(symbol) : Image(systemName: symbol),
                    symbol: symbol,
                    playsOnAppear: true,
                    replay: replay
                )
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Color.wine, in: .circle)
            }
        }
        .padding(24)
        Button { replay &+= 1 } label: { Text(verbatim: "Replay") }
    }
}
