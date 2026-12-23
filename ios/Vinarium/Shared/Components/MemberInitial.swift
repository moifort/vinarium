import SwiftUI

/// A housemate reduced to their initial on a soft disc. The colour follows the name,
/// so one person looks the same on every screen. Green and red stay with the entries
/// and the exits.
struct MemberInitial: View {
    let name: String
    let letter: String

    private static let palette: [(ground: Color, ink: Color)] = [
        (Color(light: 0xD9E7F6, dark: 0x2E4560), Color(light: 0x2F5680, dark: 0xD3E8FF)),
        (Color(light: 0xEDE1D4, dark: 0x504033), Color(light: 0x785135, dark: 0xFFE1BF)),
        (Color(light: 0xE2E3E8, dark: 0x4A4C55), Color(light: 0x4B4E5A, dark: 0xECEDF2)),
        (Color(light: 0xE3DEF7, dark: 0x443960), Color(light: 0x584689, dark: 0xE4DBFF)),
    ]

    var body: some View {
        let color = Self.palette[Self.slot(of: name)]
        Text(verbatim: letter)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(color.ink)
            // Clear of the arrow that sits in the lower right corner.
            .offset(x: -2, y: -2)
            .frame(width: 28, height: 28)
            .background(color.ground, in: Circle())
    }

    /// Nil for a blank name: there is nothing to draw then.
    static func letter(of name: String) -> String? {
        name.first { !$0.isWhitespace }.map { String($0).uppercased() }
    }

    /// Swift's `hashValue` changes at every launch, a sum of the scalars does not.
    static func slot(of name: String) -> Int {
        name.lowercased().unicodeScalars.reduce(0) { $0 + Int($1.value) } % palette.count
    }
}

#Preview {
    HStack {
        ForEach(["Camille", "Louise", "Thomas", "Élodie", "Marc"], id: \.self) {
            MemberInitial(name: $0, letter: MemberInitial.letter(of: $0) ?? "")
        }
    }
    .padding()
}
