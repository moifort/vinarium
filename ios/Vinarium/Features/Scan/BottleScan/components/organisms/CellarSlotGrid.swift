import SwiftUI

/// Every slot of a cellar as it stands: the free ones to tap, a dot where a bottle is.
/// A cellar wider than the screen scrolls sideways, opened on the slot chosen.
struct CellarSlotGrid: View {
    /// Row by row, as "A2".
    let slots: [[String]]
    let free: Set<String>
    let selected: String?
    let onSelect: (String) -> Void

    private static let spacing: CGFloat = 7
    /// The most columns that keep a slot wide enough for a finger.
    private static let fittingColumns = 6

    private var columns: Int { slots.first?.count ?? 0 }

    var body: some View {
        if columns <= Self.fittingColumns {
            rows(width: nil)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    rows(width: 50).padding(.horizontal, 20)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -20)
                .onAppear { if let selected { proxy.scrollTo(selected, anchor: .center) } }
                .onChange(of: free) { if let selected { proxy.scrollTo(selected, anchor: .center) } }
            }
        }
    }

    private func rows(width: CGFloat?) -> some View {
        VStack(spacing: Self.spacing) {
            ForEach(slots, id: \.first) { row in
                HStack(spacing: Self.spacing) {
                    ForEach(row, id: \.self) { slot in
                        cell(slot)
                            .frame(width: width)
                            .frame(maxWidth: width == nil ? .infinity : nil)
                            .id(slot)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cell(_ slot: String) -> some View {
        if free.contains(slot) {
            let isSelected = slot == selected
            Button { onSelect(slot) } label: {
                Text(verbatim: slot.paddedSlot)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isSelected ? Color.wineButtonInk : .primary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        isSelected ? Color.wineButton : Color(.secondarySystemBackground), in: .rect(cornerRadius: 13)
                    )
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Position \(slot)")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier(slot)
        } else {
            Circle()
                .fill(Color.planSlot)
                .frame(width: 13, height: 13)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityHidden(true)
        }
    }
}

extension String {
    /// "A2" written "A02", so the slots of a grid line up.
    var paddedSlot: String {
        let row = prefix(while: \.isLetter)
        let column = dropFirst(row.count)
        return column.count == 1 ? "\(row)0\(column)" : self
    }
}

#Preview {
    @Previewable @State var selected: String? = "A2"
    ScrollView {
        VStack(spacing: 30) {
            CellarSlotGrid(
                slots: CellarSlots.preview.slots,
                free: Set(CellarSlots.preview.slots.joined()).subtracting(CellarSlots.preview.occupied),
                selected: selected
            ) { selected = $0 }
            CellarSlotGrid(
                slots: CellarSlots.large.slots,
                free: Set(CellarSlots.large.slots.joined()).subtracting(CellarSlots.large.occupied),
                selected: selected
            ) { selected = $0 }
        }
        .padding(20)
    }
}
