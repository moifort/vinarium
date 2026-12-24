import SwiftUI

/// Slot tags that scroll down inside a small height when they do not all fit: the last one
/// in sight melts away, so it reads that more follow, and the first one once they have moved.
struct SlotTagScroll<Tags: View>: View {
    let height: CGFloat
    @ViewBuilder let tags: Tags

    @State private var edges = Edges(above: false, below: true)

    private struct Edges: Equatable {
        var above: Bool
        var below: Bool
    }

    private let fade: CGFloat = 18

    var body: some View {
        ScrollView(.vertical) { tags }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: height)
            .onScrollGeometryChange(for: Edges.self) { geometry in
                Edges(
                    above: geometry.contentOffset.y > 1,
                    below: geometry.contentOffset.y + geometry.containerSize.height < geometry.contentSize.height - 1
                )
            } action: { _, now in
                edges = now
            }
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [edges.above ? .clear : .black, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: fade)
                    Color.black
                    LinearGradient(colors: [.black, edges.below ? .clear : .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: fade)
                }
            }
    }
}

#Preview {
    SlotTagScroll(height: 66) {
        VStack(alignment: .trailing, spacing: 6) {
            ForEach(1..<9) { HomeWinePosition(position: .slot("A\($0)"), compact: true) }
        }
    }
    .fixedSize(horizontal: true, vertical: false)
    .padding()
}
