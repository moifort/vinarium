import SwiftUI

/// How many bottles of a wine stand in the cellar, as "×6" on the home card's red.
/// A badge beside a cellar's name; hanging, it drops from the top edge of the wine
/// page, darker where it comes out from behind.
struct CellarCountTag: View {
    let count: Int
    var style: Style = .badge

    enum Style { case badge, hanging }

    private static let red = Color(hex: 0xBD1837)

    var body: some View {
        Text(verbatim: "×\(count)")
            .font(.system(size: style == .badge ? 12.5 : 13, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, style == .badge ? 7 : 7)
            .padding(.top, style == .badge ? 0 : 9)
            .padding(.bottom, style == .badge ? 0 : 6)
            .frame(minHeight: style == .badge ? 20 : nil)
            .background {
                switch style {
                case .badge:
                    LinearGradient(colors: [.white.opacity(0.15), .clear], startPoint: .top, endPoint: .center)
                        .background(Self.red)
                        .clipShape(.rect(cornerRadius: 6))
                case .hanging:
                    LinearGradient(colors: [.black.opacity(0.3), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.25))
                        .background(Self.red)
                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(count) bouteilles en cave"))
    }
}

#Preview {
    HStack(alignment: .top, spacing: 20) {
        CellarCountTag(count: 2)
        CellarCountTag(count: 12, style: .hanging)
    }
    .padding()
}
