import SwiftUI

struct JournalEventRow: View {
    let row: JournalRow
    let first: Bool
    let last: Bool
    var showsCellar = true
    @Environment(\.dynamicTypeSize) private var typeSize

    static let ground = Color(light: 0xFFFFFF, dark: 0x2C2C2E)

    var body: some View {
        CellarActivityRow(
            item: row.wine.activityItem(index: row.id), ground: Self.ground,
            first: first, last: last, singleLine: true, exitCount: row.bottles.count
        ) {
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        member
                        HStack(spacing: 5) { place }
                    }
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 5) {
                            member
                            place
                        }
                        HStack(spacing: 5) {
                            shortenedMember
                            place
                        }
                    }
                }
            }
            .foregroundStyle(Color(light: 0x5D5D66, dark: 0xC5C5CE))
        }
    }

    @ViewBuilder private var member: some View {
        if let name = row.wine.memberName { MemberTag(name: name) }
    }

    /// On a tight row an everyday name stays whole and the cellar is cut, its colour
    /// still tells it apart. A long name is capped, so the cellar keeps some room.
    @ViewBuilder private var shortenedMember: some View {
        if let name = row.wine.memberName {
            MemberTag(name: name)
                .frame(maxWidth: 72, alignment: .leading)
                .fixedSize(horizontal: name.count < 9, vertical: false)
                .layoutPriority(1)
        }
    }

    @ViewBuilder private var place: some View {
        if showsCellar, let cellar = row.cellar {
            CellarTag(name: cellar, cellarID: row.cellarID)
        }
        ForEach(row.slots.prefix(2).indices, id: \.self) { index in
            HomeWinePosition(position: row.slots[index], compact: true)
                .fixedSize()
                .layoutPriority(2)
        }
    }
}

#if DEBUG
#Preview {
    let rows = JournalDay.group(HistoryPage.sample.events).first?.rows ?? []
    VStack(spacing: 0) {
        ForEach(rows) { row in
            JournalEventRow(row: row, first: row.id == rows.first?.id, last: row.id == rows.last?.id)
        }
    }
    .background(JournalEventRow.ground)
}
#endif
