import SwiftUI

struct InteractiveStarRating: View {
    @Binding var rating: Int
    var total: Int = 5
    /// Tapping the current star clears the rating.
    var allowsUnset: Bool = true

    var body: some View {
        HStack(spacing: 12) {
            ForEach(1...total, id: \.self) { star in
                Image(systemName: star <= rating ? "star.fill" : "star")
                    .foregroundStyle(star <= rating ? .yellow : .gray.opacity(0.4))
                    .font(.title)
                    .scaleEffect(star == rating ? 1.15 : 1.0)
                    .animation(.spring(duration: 0.2), value: rating)
                    .accessibilityIdentifier("star-rating-\(star)")
            }
        }
        .starRatingInput(
            rating: rating,
            total: total,
            allowsUnset: allowsUnset,
            onPreview: { if let star = $0 { rating = star } },
            onCommit: { rating = $0 }
        )
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Note : \(rating) sur \(total)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if rating < total { rating += 1 }
            case .decrement: if rating > (allowsUnset ? 0 : 1) { rating -= 1 }
            @unknown default: break
            }
        }
    }
}

#Preview {
    @Previewable @State var rating = 3
    InteractiveStarRating(rating: $rating)
}
