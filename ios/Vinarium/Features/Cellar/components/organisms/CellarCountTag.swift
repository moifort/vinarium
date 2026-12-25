import SwiftUI

/// How many bottles of a wine are meant, as "×6" on the home card's red, beside a name.
struct CellarCountTag: View {
    let count: Int

    var body: some View {
        Text(verbatim: "×\(count)")
            .font(.system(size: 12.5, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .frame(minHeight: 20)
            .background {
                LinearGradient(colors: [.white.opacity(0.15), .clear], startPoint: .top, endPoint: .center)
                    .background(Color(hex: 0xBD1837))
                    .clipShape(.rect(cornerRadius: 6))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(count) bouteilles en cave"))
    }
}

#Preview {
    HStack(spacing: 20) {
        CellarCountTag(count: 2)
        CellarCountTag(count: 12)
    }
    .padding()
}
