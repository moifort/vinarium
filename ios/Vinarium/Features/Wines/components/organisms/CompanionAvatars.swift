import SwiftUI

/// The adjacent text names the group for VoiceOver.
struct CompanionAvatars: View {
    let people: [TastingCompanion]
    let size: CGFloat
    let border: Color
    var overflowInk: Color = .secondary
    var overflowFill: Color = Color(uiColor: .secondarySystemBackground)

    var body: some View {
        HStack(spacing: -size / 4) {
            ForEach(people.prefix(3), id: \.name) { person in
                Group {
                    if let data = person.thumbnail, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Text(verbatim: person.initials)
                            .foregroundStyle(.white)
                            .frame(width: size, height: size)
                            .background(LinearGradient(
                                colors: [Color(hex: 0xB97182), Color(hex: 0x842A50)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ))
                    }
                }
                .frame(width: size, height: size)
                .clipShape(Circle())
                .background(Circle().fill(border).padding(-1.75))
            }
            if people.count > 3 {
                Text(verbatim: "+\(people.count - 3)")
                    .foregroundStyle(overflowInk)
                    .frame(width: size, height: size)
                    .background(overflowFill, in: .circle)
                    .background(Circle().fill(border).padding(-1.75))
            }
        }
        .font(.system(size: size * 0.37, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .fixedSize()
        .accessibilityHidden(true)
    }
}

#Preview {
    CompanionAvatars(
        people: ["Camille Roy", "Julien Blanc", "Léa Martin", "Alice"].map { .init(name: $0) },
        size: 26, border: Color(uiColor: .systemBackground)
    )
}
