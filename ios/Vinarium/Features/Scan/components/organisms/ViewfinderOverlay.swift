import SwiftUI

/// The frame the bottle stands in. It is what the photo keeps, not a decoration:
/// the camera focuses inside it and cuts the shot around it.
struct ViewfinderOverlay: View {
    let guidance: CameraGuidance

    /// Tall like a bottle, in a view of the given size.
    nonisolated static func frame(in size: CGSize) -> CGRect {
        let height = size.height * 0.625
        let width = min(size.width * 0.66, height * 0.5)
        return CGRect(x: (size.width - width) / 2, y: size.height * 0.134, width: width, height: height)
    }

    /// What the photo keeps: the frame and a margin, wider on the sides so a label
    /// shot from up close is not cut.
    nonisolated static func photoFrame(in size: CGSize) -> CGRect {
        let frame = frame(in: size)
        return frame.insetBy(dx: -frame.width * 0.2, dy: -frame.height * 0.08)
            .intersection(CGRect(origin: .zero, size: size))
    }

    private var tint: Color {
        switch guidance {
        case .framing: .white
        case .ready: .green
        case .tooDark, .glare, .moving: .yellow
        }
    }

    var body: some View {
        GeometryReader { geo in
            let frame = Self.frame(in: geo.size)

            Path { path in
                path.addRect(CGRect(origin: .zero, size: geo.size))
                path.addRoundedRect(in: frame, cornerSize: CGSize(width: 26, height: 26))
            }
            .fill(.black.opacity(0.45), style: FillStyle(eoFill: true))

            ViewfinderCorners(radius: 26, arm: 44)
                .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)

            CameraGuidancePill(guidance: guidance, framing: "Bouteille entière dans le cadre")
                .position(x: frame.midX, y: frame.maxY + 32)
        }
        .animation(.easeInOut(duration: 0.2), value: guidance)
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}

private struct ViewfinderCorners: Shape {
    let radius: CGFloat
    let arm: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY),
        ]
        for corner in corners {
            let x: CGFloat = corner.x == rect.minX ? 1 : -1
            let y: CGFloat = corner.y == rect.minY ? 1 : -1
            path.move(to: CGPoint(x: corner.x, y: corner.y + y * arm))
            path.addLine(to: CGPoint(x: corner.x, y: corner.y + y * radius))
            path.addQuadCurve(to: CGPoint(x: corner.x + x * radius, y: corner.y), control: corner)
            path.addLine(to: CGPoint(x: corner.x + x * arm, y: corner.y))
        }
        return path
    }
}

#Preview("Cadrage") {
    ViewfinderOverlay(guidance: .framing).background(.gray)
}

#Preview("Trop sombre") {
    ViewfinderOverlay(guidance: .tooDark).background(.gray)
}

#Preview("Prêt") {
    ViewfinderOverlay(guidance: .ready).background(.gray)
}
