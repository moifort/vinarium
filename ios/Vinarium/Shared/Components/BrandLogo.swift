import SwiftUI

/// Branding for the login and onboarding screens: the tilted wine glass of the
/// app icon, without its tile, settling in once with a short spring (no loop).
/// Drawn from `design/app-icon/BrandGlass.svg` and its dark variant.
struct BrandLogo: View {
    var height: CGFloat = 100

    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(.brandGlass)
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .scaleEffect(appeared || reduceMotion ? 1 : 0.85, anchor: .bottom)
            .opacity(appeared ? 1 : 0)
            .animation(.spring(duration: 0.6, bounce: 0.3), value: appeared)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: "Vinarium"))
            .onAppear { appeared = true }
    }
}

#Preview("Logo") {
    BrandLogo()
        .padding(40)
}

#Preview("Dark") {
    BrandLogo()
        .padding(40)
        .preferredColorScheme(.dark)
}
