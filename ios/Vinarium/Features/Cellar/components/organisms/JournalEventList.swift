import SwiftUI

struct JournalEventList: View {
    let days: [JournalDay]
    /// The cellar the journal is titled after, which its rows do not repeat.
    var cellarID: String?
    let open: (DashboardHistoryEvent) -> Void
    @Environment(\.calendar) private var calendar

    var body: some View {
        ForEach(days) { day in
            VStack(alignment: .leading, spacing: 9) {
                title(for: day.id)
                    .font(.headline)
                    .padding(.leading, 4)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(day.rows) { row in
                        JournalButton(row: row, cellarID: cellarID, first: row.id == day.rows.first?.id, last: row.id == day.rows.last?.id, open: open)
                    }
                }
                .background(JournalEventRow.ground)
                .clipShape(.rect(cornerRadius: 22))
            }
        }
    }

    private func title(for date: Date) -> Text {
        if calendar.isDateInToday(date) { return Text("Aujourd’hui") }
        if calendar.isDateInYesterday(date) { return Text("Hier") }
        let style = Date.FormatStyle().day().month(.wide)
        return Text(date, format: calendar.isDate(date, equalTo: .now, toGranularity: .year) ? style : style.year())
    }
}

private struct JournalButton: View {
    let row: JournalRow
    let cellarID: String?
    let first: Bool
    let last: Bool
    let open: (DashboardHistoryEvent) -> Void
    @State private var choosing = false

    var body: some View {
        Button {
            if row.bottles.count > 1 { choosing = true } else { open(row.wine) }
        } label: {
            JournalEventRow(row: row, first: first, last: last, showsCellar: cellarID == nil || row.cellarID != cellarID)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(row.wine.isEntry ? "journal-entry" : "journal-exit")
        .overlay(alignment: .top) {
            if !first { Divider().padding(.leading, 48) }
        }
        .confirmationDialog(row.wine.wineName, isPresented: $choosing, titleVisibility: .visible) {
            ForEach(row.bottles.indices, id: \.self) { index in
                let event = row.bottles[index]
                Button {
                    open(event)
                } label: {
                    Text(verbatim: "\(index + 1) · \(event.place.text) · \(event.date.formatted(date: .omitted, time: .shortened))")
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    ScrollView {
        JournalEventList(
            days: JournalDay.group(HistoryPage.sample.events),
            open: { _ in }
        )
    }
}
#endif
