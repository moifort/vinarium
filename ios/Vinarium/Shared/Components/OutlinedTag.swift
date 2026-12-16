import SwiftUI

/// A short state in a thin outline, in capitals, as Shiori tags a recording "Audio": the
/// home's "PRÊT À DÉGUSTER" under the wine's slot. No icon and no fill. Given the ground
/// it stands on, it draws that ground again behind its words, softly blurred and with no
/// colour of its own, so the print under them never fights them.
struct OutlinedTag<Ground: View>: View {
    let text: String
    /// The words and the outline, the outline a little lighter.
    var ink: Color
    /// The ground under the tag, filling the coordinate space `groundSpace` names; nil
    /// leaves the tag clear.
    private let ground: Ground?
    private let groundSpace: String

    /// The radius of the blur, and the margin drawn round the tag so its edges blur
    /// from the ground beyond them.
    private static var blur: CGFloat { 4 }
    private static var margin: CGFloat { 8 }

    init(text: String, ink: Color, groundSpace: String, @ViewBuilder ground: () -> Ground) {
        self.text = text
        self.ink = ink
        self.ground = ground()
        self.groundSpace = groundSpace
    }

    var body: some View {
        Text(text.localizedUppercase)
            .font(.system(size: 11, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(ink)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background { blurredGround }
            .overlay {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(ink.opacity(0.75), lineWidth: 1)
            }
            // Read as written, not spelled out in capitals.
            .accessibilityLabel(Text(text))
    }

    /// The ground drawn again where the tag stands, only the patch round it, blurred.
    @ViewBuilder
    private var blurredGround: some View {
        if let ground {
            GeometryReader { proxy in
                if let space = proxy.bounds(of: .named(groundSpace)) {
                    let margin = Self.margin
                    ground
                        .frame(width: space.width, height: space.height, alignment: .top)
                        .offset(x: space.minX + margin, y: space.minY + margin)
                        .frame(
                            width: proxy.size.width + 2 * margin,
                            height: proxy.size.height + 2 * margin,
                            alignment: .topLeading
                        )
                        .clipped()
                        .blur(radius: Self.blur, opaque: true)
                        .padding(-margin)
                }
            }
            .clipShape(.rect(cornerRadius: 3))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension OutlinedTag where Ground == EmptyView {
    /// A tag with nothing behind its words.
    init(text: String, ink: Color) {
        self.text = text
        self.ink = ink
        ground = nil
        groundSpace = ""
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        OutlinedTag(text: "Prêt à déguster", ink: Color(hex: 0x692037), groundSpace: "preview") {
            LinearGradient(colors: [.orange, .purple], startPoint: .leading, endPoint: .trailing)
        }
        OutlinedTag(text: "À ouvrir avant 2027", ink: Color(hex: 0x692037))
        OutlinedTag(text: "Prêt à déguster", ink: .white)
            .padding(6)
            .background(Color(hex: 0x10172D))
    }
    .padding()
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(hex: 0xBAC7E1))
    .coordinateSpace(.named("preview"))
}
