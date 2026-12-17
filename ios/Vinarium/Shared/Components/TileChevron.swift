import SwiftUI

/// A disclosure indicator that stays legible over a map as well as a plain tile.
struct TileChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 11, weight: .semibold))
            .frame(width: 23, height: 23)
            .background(.regularMaterial, in: .circle)
            .accessibilityHidden(true)
    }
}

#Preview {
    TileChevron().padding().background(Color(.secondarySystemBackground))
}
