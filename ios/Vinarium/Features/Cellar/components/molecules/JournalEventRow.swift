import SwiftUI

struct JournalEventRow: View {
    let row: JournalRow
    let first: Bool
    let last: Bool

    static let ground = Color(light: 0xFFFFFF, dark: 0x2C2C2E)

    var body: some View {
        CellarActivityRow(
            item: row.wine.activityItem(index: row.id), ground: Self.ground,
            first: first, last: last, singleLine: true
        ) {
            MemberTagLine(name: row.wine.memberName) {
                HStack(spacing: 5) {
                    if let cellar = row.cellar {
                        Text(verbatim: cellar.localizedUppercase)
                            .font(.caption2.weight(.semibold))
                            .tracking(0.35)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .frame(minHeight: 20)
                            .background(.quaternary, in: .rect(cornerRadius: 5))
                            .accessibilityLabel(Text(verbatim: cellar))
                    }
                    ForEach(row.slots.prefix(2).indices, id: \.self) { index in
                        HomeWinePosition(position: row.slots[index], compact: true)
                    }
                    if row.bottles.count > 1 {
                        CellarCountTag(count: row.bottles.count)
                            .accessibilityLabel(Text("\(row.bottles.count) bouteilles sorties"))
                            .fixedSize()
                    }
                }
                .foregroundStyle(Color(light: 0x5D5D66, dark: 0xC5C5CE))
            }
        }
    }
}

#if DEBUG
#Preview {
    let rows = JournalDay.group(HistoryPage.sample.events, cellars: HistoryPage.sample.cellars ?? []).first?.rows ?? []
    VStack(spacing: 0) {
        ForEach(rows) { row in
            JournalEventRow(row: row, first: row.id == rows.first?.id, last: row.id == rows.last?.id)
        }
    }
    .background(JournalEventRow.ground)
}
#endif
