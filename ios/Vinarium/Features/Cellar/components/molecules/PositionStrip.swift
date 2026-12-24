import SwiftUI

/// A row of coordinates scrolling sideways. While some lie past the trailing edge,
/// the edge fades out over the chip it cuts; once scrolled, the leading edge does too.
struct PositionStrip: View {
    let positions: [String]
    /// How many bottles stand beside the slots, in wine cases; none, no label.
    var cased = 0

    @State private var fades = Edges()

    private struct Edges: Equatable {
        var leading = false
        var trailing = false
    }

    private static let fade: CGFloat = 28

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 3) {
                ForEach(positions, id: \.self) { position in
                    HomeWinePosition(position: .slot(position), compact: true, dense: true)
                }
                if cased > 0 { CaseLabel(text: "\(cased) bouteilles") }
            }
        }
        .foregroundStyle(Color.winePlanLit)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onScrollGeometryChange(for: Edges.self) { geometry in
            let offset = geometry.contentOffset.x + geometry.contentInsets.leading
            let hidden = geometry.contentSize.width - geometry.containerSize.width - offset
            return Edges(leading: offset > 1, trailing: hidden > 1)
        } action: { _, edges in
            fades = edges
        }
        .mask {
            HStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fades.leading ? Self.fade : 0)
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fades.trailing ? Self.fade : 0)
            }
        }
        .animation(.easeOut(duration: 0.15), value: fades)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        PositionStrip(positions: ["A1", "A5"])
        PositionStrip(positions: ["C08–10", "M63–64", "X92"])
        PositionStrip(positions: ["A1"], cased: 6)
    }
    .frame(width: 140)
    .padding()
}
