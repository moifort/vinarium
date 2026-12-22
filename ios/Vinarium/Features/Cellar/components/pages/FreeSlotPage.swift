import SwiftUI

/// What can go into a free slot: a bottle to scan, or one already in the cellar.
struct FreeSlotPage: View {
    let label: String
    let cellarName: String
    let onAction: (Action) -> Void

    enum Action {
        case scan, move, close
    }

    @State private var height: CGFloat = 230

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SlotSheetHeader(
                    title: String(localized: "Emplacement \(label)"),
                    subtitle: "\(cellarName) · \(String(localized: "Place libre"))",
                    onClose: { onAction(.close) }
                )
                VStack(spacing: 0) {
                    row("Scanner une étiquette", systemImage: "viewfinder") { onAction(.scan) }
                        .accessibilityIdentifier("free-slot-scan")
                    Divider().padding(.leading, 54)
                    row("Déplacer une bouteille ici", systemImage: "arrow.left.arrow.right") { onAction(.move) }
                        .accessibilityIdentifier("free-slot-move")
                }
                .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 22, style: .continuous))
            }
            .padding(20)
            .padding(.top, 8)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
    }

    private func row(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.tint)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(title)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        FreeSlotPage(label: "A02", cellarName: "Cuisine", onAction: { _ in })
    }
}
