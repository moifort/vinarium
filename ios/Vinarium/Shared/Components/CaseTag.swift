import SwiftUI

/// Says that bottles come in a wine case, in the colour of its wood.
struct CaseTag: View {
    var count = 1

    var body: some View {
        Group {
            if count > 1 { Text("\(count) caisses") } else { Text("Caisse") }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Color(light: 0x75491B, dark: 0xF0C792))
        .lineLimit(1)
        .padding(.horizontal, 7)
        .frame(minHeight: 20)
        .background(Color(light: 0xF1E2CD, dark: 0x3F2E1C), in: .rect(cornerRadius: 6))
    }
}

#Preview {
    VStack {
        CaseTag()
        CaseTag(count: 2)
    }
}
