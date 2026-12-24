import SwiftUI

/// A wooden wine crate seen from the front, drawn on a 24 point grid: no symbol of the
/// system shows one. Takes the foreground style.
struct WineCrateIcon: View {
    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width, geometry.size.height) / 24
            Crate()
                .stroke(style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round, lineJoin: .round))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private struct Crate: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path(CGRect(x: 3, y: 7.5, width: 18, height: 11.5))
            for y in [11.3, 15.2] {
                path.move(to: CGPoint(x: 3, y: y))
                path.addLine(to: CGPoint(x: 21, y: y))
            }
            for x in [6.0, 18.0] {
                path.move(to: CGPoint(x: x, y: 7.5))
                path.addLine(to: CGPoint(x: x, y: 19))
            }
            let scale = min(rect.width, rect.height) / 24
            return path.applying(CGAffineTransform(scaleX: scale, y: scale))
        }
    }
}

#Preview {
    WineCrateIcon().frame(width: 46, height: 46).foregroundStyle(Color.wineInk)
}
