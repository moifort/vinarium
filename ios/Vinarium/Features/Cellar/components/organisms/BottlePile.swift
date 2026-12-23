import SwiftUI

/// Bottles stacked on their sides, seen from the end: a cellar without slots, drawn
/// with the dots of the small plans. The lit bottles are fixed: they say nothing of
/// where a bottle is, nor how many there are.
struct BottlePile: View {
    /// From the centre of a bottle to the next one in its row.
    var pitch: CGFloat = 18
    var lit: Color = .winePlanLit
    var rest: Color = .planSlot

    private static let rows = [[true, false], [false, true, false], [false, true, false, false]]

    var body: some View {
        let bottle = pitch * 0.844
        VStack(spacing: pitch * 0.917 - bottle) {
            ForEach(Self.rows.indices, id: \.self) { row in
                HStack(spacing: pitch - bottle) {
                    ForEach(Self.rows[row].indices, id: \.self) { index in
                        Circle()
                            .fill(Self.rows[row][index] ? lit : rest)
                            .frame(width: bottle, height: bottle)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 24) {
        BottlePile()
        BottlePile(pitch: 9)
        BottlePile(pitch: 7)
        Image("bottle.pile").font(.title)
    }
    .padding()
}
