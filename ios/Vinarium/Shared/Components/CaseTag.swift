import SwiftUI

/// Says that bottles come in a wine case, in the colour of its wood.
struct CaseTag: View {
    var count = 1
    /// How many bottles it holds, once they stand in a cellar.
    var bottles: Int? = nil

    var body: some View {
        CaseLabel(text: text)
    }

    private var text: LocalizedStringKey {
        switch (count > 1, bottles) {
        case (false, nil): "Caisse"
        case (true, nil): "\(count) caisses"
        case let (false, bottles?): "Caisse de \(bottles)"
        case let (true, bottles?): "\(count) caisses, \(bottles)"
        }
    }
}

/// The wood-coloured tag of what stands in a wine case.
struct CaseLabel: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color(light: 0x75491B, dark: 0xF0C792))
            .lineLimit(1)
            // Beside a four-figure price on a card, the count shrinks rather than losing its end.
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 7)
            .frame(minHeight: 20)
            .background(Color(light: 0xF1E2CD, dark: 0x3F2E1C), in: .rect(cornerRadius: 6))
    }
}

#Preview {
    VStack {
        CaseTag()
        CaseTag(count: 2)
        CaseTag(bottles: 6)
        CaseTag(count: 2, bottles: 24)
        CaseLabel(text: "\(6) bouteilles")
    }
}
