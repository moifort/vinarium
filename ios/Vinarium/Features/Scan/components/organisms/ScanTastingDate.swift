import SwiftUI

/// The day the bottle was tasted, beside the title of its tasting: a tap opens the calendar.
struct ScanTastingDate: View {
    @Binding var date: Date

    @State private var showsCalendar = false

    var body: some View {
        Button { showsCalendar = true } label: {
            Label {
                if Calendar.current.isDateInToday(date) {
                    Text("Aujourd'hui")
                } else {
                    Text(date, format: .dateTime.day().month(.abbreviated).year())
                }
            } icon: {
                Image(systemName: "calendar")
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Color.wineInk)
            .fixedSize()
            .contentShape(.rect.inset(by: -12))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Dégustée le")
        .accessibilityIdentifier("review-tasting-date")
        .popover(isPresented: $showsCalendar) {
            DatePicker("Dégustée le", selection: $date, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.graphical)
                .tint(Color.wineInk)
                .frame(width: 320)
                .padding(12)
                .presentationCompactAdaptation(.popover)
        }
    }
}

#Preview {
    @Previewable @State var today = Date()
    @Previewable @State var earlier = Date(timeIntervalSince1970: 1_790_000_000)
    VStack(spacing: 24) {
        ScanTastingDate(date: $today)
        ScanTastingDate(date: $earlier)
    }
    .padding()
}
