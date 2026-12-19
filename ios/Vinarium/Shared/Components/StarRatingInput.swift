import SwiftUI

/// Turns a row of equally sized stars into a rating control: a tap picks the star
/// under the finger, and a slide across the row follows it, from one star at the far
/// left to all of them at the far right. Tapping the star already chosen clears the
/// rating when `allowsUnset` is on.
///
/// While the finger slides, `onPreview` receives the star under it so the row can
/// fill as it moves; `nil` once the finger lifts. `onCommit` receives the final
/// rating once, so a rating saved over the network is saved once per gesture.
struct StarRatingInput: ViewModifier {
    let rating: Int
    var total: Int = 5
    var allowsUnset: Bool = true
    var onPreview: (Int?) -> Void = { _ in }
    let onCommit: (Int) -> Void

    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .contentShape(.rect)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .gesture(
                SpatialTapGesture().onEnded { tap in
                    let star = star(at: tap.location.x)
                    onCommit(star == rating && allowsUnset ? 0 : star)
                }
            )
            // A slide needs some travel first, so a vertical scroll that starts on the
            // stars is not taken for a rating.
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { drag in onPreview(star(at: drag.location.x)) }
                    .onEnded { drag in
                        onPreview(nil)
                        onCommit(star(at: drag.location.x))
                    }
            )
    }

    /// The star under a horizontal position, clamped to the row: past either end,
    /// the first or the last star.
    private func star(at x: CGFloat) -> Int {
        guard width > 0 else { return rating }
        return min(max(Int(x / (width / CGFloat(total))) + 1, 1), total)
    }
}

extension View {
    func starRatingInput(
        rating: Int,
        total: Int = 5,
        allowsUnset: Bool = true,
        onPreview: @escaping (Int?) -> Void = { _ in },
        onCommit: @escaping (Int) -> Void
    ) -> some View {
        modifier(StarRatingInput(
            rating: rating,
            total: total,
            allowsUnset: allowsUnset,
            onPreview: onPreview,
            onCommit: onCommit
        ))
    }
}

#Preview {
    @Previewable @State var rating = 3
    @Previewable @State var preview: Int?
    let shown = preview ?? rating
    HStack(spacing: 12) {
        ForEach(1...5, id: \.self) { star in
            Image(systemName: star <= shown ? "star.fill" : "star")
                .foregroundStyle(star <= shown ? .yellow : .gray)
                .font(.title)
        }
    }
    .starRatingInput(rating: rating, onPreview: { preview = $0 }, onCommit: { rating = $0 })
}
