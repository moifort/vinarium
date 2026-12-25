import SwiftUI

/// A bottle turning on itself, on the home of an empty cellar: a Grange des Pères 1985 in
/// green Bordeaux glass, photographed like every bottle of the app (`BottlePhotograph`). The
/// glass and its light stay still, as on a real bottle turned by hand; only the label
/// travels round, cut in thin strips laid on the cylinder, so it narrows towards the edges,
/// passes under the shade of the glass and disappears behind. One turn every nine seconds
/// from the moment it appears, label face on, held face on when Reduce Motion is on. Drawn in
/// the 100 × 300 space of `BottleArtwork`, scaled to `height`.
///
/// The bottle and the label are each worked out once, as images, and a frame only slices
/// the label: drawing its words again on every frame kept the main thread busy. The turn
/// runs at 30 frames a second, plenty for a turn of nine, and stops while the bottle is
/// scrolled out of sight or covered.
struct SpinningBottle: View {
    var height: CGFloat = 330
    /// The time of one whole turn.
    var period: TimeInterval = 9

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    /// When the bottle came on screen: the turn counts from there, so it opens face
    /// on, its label read first, and starts turning with the page rather than
    /// joining a turn already halfway round.
    @State private var shownAt = Date()
    @State private var stage: Stage?
    @State private var isOnScreen = true

    /// The images a frame is made of.
    private struct Stage {
        let table: BottlePhotograph.Turntable
        let label: Image
    }

    private static let shape = BottleArtwork.Shape.bordeaux
    /// The glass's radius at the label, whose paper wraps the front half.
    private static let radius = (shape.barrel.right - shape.barrel.left) / 2
    private static let span = Double.pi
    private static let labelLength = radius * CGFloat(span)
    /// How many strips the label is cut in: enough that the bend never shows.
    private static let strips = 48

    var body: some View {
        let scale = height / 300
        ZStack {
            if let stage {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !isOnScreen)) { timeline in
                    let angle = reduceMotion ? 0 : max(0, timeline.date.timeIntervalSince(shownAt))
                        .truncatingRemainder(dividingBy: period) / period * 2 * .pi
                    Canvas { context, _ in
                        context.scaleBy(x: scale, y: scale)
                        Self.draw(stage, angle: angle, in: context)
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(width: 100 * scale, height: height)
        .onScrollVisibilityChange(threshold: 0.01) { isOnScreen = $0 }
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
        .task(id: height * displayScale) { await setStage() }
        .accessibilityHidden(true)
    }

    private func setStage() async {
        let density = height / 300 * displayScale
        let renderer = ImageRenderer(
            content: SpinningBottleLabel(scale: 1).frame(width: Self.labelLength, height: Self.shape.label.height)
        )
        renderer.scale = density * 1.35
        let look = BottleArtwork.LabelLook.looks(of: .chateau)[0]
        let bottle = BottleArtwork.Style(shape: Self.shape, glass: .green, capsule: .bordeaux, look: look).bottle
        let table = await Task.detached(priority: .userInitiated) {
            BottlePhotograph.turntable(bottle, density: density)
        }.value
        guard !Task.isCancelled, let table, let label = renderer.uiImage else { return }
        if stage == nil { shownAt = Date() }
        withAnimation(.easeOut(duration: 0.2)) { stage = Stage(table: table, label: Image(uiImage: label)) }
    }

    private static func draw(_ stage: Stage, angle: Double, in context: GraphicsContext) {
        let whole = CGRect(x: 0, y: 0, width: 100, height: 300), band = shape.label
        context.draw(Image(decorative: stage.table.glass, scale: 1), in: whole)

        // The label, strip by strip: each one lands where its angle on the cylinder
        // projects, nearer the eye in the middle, and the strips facing away are not drawn.
        let flat = context.resolve(stage.label)
        let center = (shape.barrel.left + shape.barrel.right) / 2
        let step = span / Double(strips), width = labelLength / CGFloat(strips)
        var papered = Path()
        for index in 0..<strips {
            let from = -span / 2 + Double(index) * step - angle
            let to = from + step
            guard cos((from + to) / 2) > 0 else { continue }
            let x0 = center + radius * CGFloat(sin(from))
            let x1 = center + radius * CGFloat(sin(to))
            guard x1 > x0 else { continue }
            let far = stage.table.distance, eye = stage.table.eye
            let zoom = far / (far - radius * CGFloat(cos((from + to) / 2)))
            let top = eye + (band.minY - eye) * zoom, tall = band.height * zoom
            // A hair of overlap, so the seams between strips never show.
            let strip = CGRect(x: x0 - 0.15, y: top, width: x1 - x0 + 0.3, height: tall)
            papered.addRect(strip)
            var slice = context
            slice.clip(to: Path(strip))
            let stretch = (x1 - x0) / width
            slice.draw(flat, in: CGRect(x: x0 - CGFloat(index) * width * stretch, y: top, width: labelLength * stretch, height: tall))
        }

        // The light of the round glass does not turn with the label.
        var shaded = context
        shaded.clip(to: papered)
        shaded.draw(Image(decorative: stage.table.shade, scale: 1), in: whole)
    }
}

/// The label of the turning bottle, laid flat: cream paper, a thin frame, the domaine
/// in italic serif and the vintage. Proper names, written as they are in every language.
private struct SpinningBottleLabel: View {
    let scale: CGFloat

    private let ink = Color(hex: 0x1D1916)
    private let faded = Color(hex: 0x3A332C)

    var body: some View {
        ZStack {
            Color(hex: 0xF3ECDC)
            VStack(spacing: 0) {
                Text(verbatim: "DOMAINE DE LA")
                    .font(.custom("Georgia", fixedSize: 4.5 * scale))
                    .tracking(1 * scale)
                    .foregroundStyle(faded)
                Text(verbatim: "Grange")
                    .font(.custom("Georgia-Italic", fixedSize: 12.7 * scale))
                    .foregroundStyle(ink)
                    .padding(.top, 4.5 * scale)
                Text(verbatim: "des Pères")
                    .font(.custom("Georgia-Italic", fixedSize: 10.5 * scale))
                    .foregroundStyle(ink)
                Rectangle()
                    .fill(Color(hex: 0x7A2A2A))
                    .frame(width: 20 * scale, height: 0.65 * scale)
                    .padding(.vertical, 5 * scale)
                Text(verbatim: "1985")
                    .font(.custom("Georgia", fixedSize: 9 * scale))
                    .foregroundStyle(ink)
                Text(verbatim: "LANGUEDOC · VIN ROUGE")
                    .font(.custom("Georgia", fixedSize: 3.3 * scale))
                    .tracking(0.4 * scale)
                    .foregroundStyle(faded)
                    .padding(.top, 7 * scale)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                Rectangle().strokeBorder(Color(hex: 0x2A2420), lineWidth: 0.55 * scale)
            }
            .padding(.horizontal, 5.5 * scale)
            .padding(.vertical, 3.6 * scale)
        }
    }
}

#Preview("Spinning bottle") {
    SpinningBottle()
        .padding()
}
