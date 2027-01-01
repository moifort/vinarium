import SwiftUI

/// An average on five, after its star: "★ 4,3".
struct AverageRating: View {
    let average: Double
    var size: CGFloat = 13
    var star = Color.yellow

    /// The star over a picture, where the system's yellow lacks light.
    static let overPicture = Color(hex: 0xFFD60A)

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .font(.system(size: size - 2))
                .foregroundStyle(star)
            Text(verbatim: value)
                .font(.system(size: size, weight: .semibold))
                .monospacedDigit()
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Note moyenne : \(value) sur 5"))
    }

    private var value: String { average.formatted(.number.precision(.fractionLength(1))) }
}

#Preview {
    VStack {
        AverageRating(average: 4.3)
        AverageRating(average: 5, size: 15)
    }
}
