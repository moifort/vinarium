import SwiftUI

/// The rating under a wine's name, on its page as on the scan's review: a tap or a slide
/// sets the stars, a tap on the current one clears them. A favourite's heart goes before.
struct WineHeroRating: View {
    let rating: Int
    let isFavorite: Bool
    let onRate: (Int) -> Void

    /// The star under the finger while it slides across the row.
    @State private var draggedStars: Int?

    var body: some View {
        HStack(spacing: 12) {
            if isFavorite {
                Image(systemName: "heart.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(light: 0xC92245, dark: 0xFF5169))
                    .accessibilityLabel("Favori")
                    .accessibilityIdentifier("hero-favorite")
                Rectangle()
                    .fill(Color(.systemGray3))
                    .frame(width: 1, height: 16)
                    .accessibilityHidden(true)
            }
            stars
        }
        .frame(minHeight: 30)
    }

    private var stars: some View {
        let shown = draggedStars ?? rating
        return HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= shown ? "star.fill" : "star")
                    .font(.system(size: 15))
                    .foregroundStyle(star <= shown ? AnyShapeStyle(.yellow) : AnyShapeStyle(.secondary))
                    .frame(width: 26, height: 30)
            }
        }
        // Touched on 44 points, drawn on 30.
        .padding(.vertical, 7)
        .starRatingInput(rating: rating, onPreview: { draggedStars = $0 }, onCommit: onRate)
        .padding(.vertical, -7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Note : \(shown) sur \(5)"))
        .accessibilityIdentifier("hero-rating")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if shown < 5 { onRate(shown + 1) }
            case .decrement: if shown > 0 { onRate(shown - 1) }
            @unknown default: break
            }
        }
    }
}

#Preview {
    @Previewable @State var rating = 4
    VStack(spacing: 24) {
        WineHeroRating(rating: rating, isFavorite: true) { rating = $0 }
        WineHeroRating(rating: 0, isFavorite: false) { _ in }
    }
    .padding()
}
