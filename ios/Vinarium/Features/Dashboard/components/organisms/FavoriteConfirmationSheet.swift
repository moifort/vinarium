import SwiftUI

/// Asks before the hero's heart adds a wine to the favourites or takes it off: the
/// action as the title, the bottle beside its name, vintage, appellation, kind and slot,
/// and one button that repeats the action. Nothing about a tasting is asked.
struct FavoriteConfirmationSheet: View {
    let item: FeaturedWineCarousel.Item
    let onConfirm: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false

    private var action: LocalizedStringKey {
        item.isFavorite ? "Retirer des favoris" : "Ajouter aux favoris"
    }

    /// "Rouge · B4", the cellar's name before the slot once there are several.
    private var kindLine: String {
        let kind = item.subtype?.label ?? (item.beverageType == .wine ? item.color?.label : nil) ?? item.beverageType.label
        guard item.hasSlot else {
            return [kind, item.cellarDisplayName].compactMap(\.self).joined(separator: " · ")
        }
        let cellar = item.hasMultipleCellars ? item.cellarDisplayName : nil
        let place = cellar.map { "\($0) \(item.position)" } ?? item.position
        return [kind, place].joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(action)
                    .font(.system(size: 21, weight: .semibold))
                    .tracking(-0.7)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color(.tertiarySystemFill)))
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Fermer"))
            }

            HStack(alignment: .center, spacing: 16) {
                BottleArtwork(
                    style: item.style, producer: item.producer, name: item.name, vintage: item.vintage,
                    appellation: item.appellation, classification: item.classification, height: 150
                )
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: [item.name, item.vintage.map { String($0) }].compactMap(\.self).joined(separator: " · "))
                        .font(.system(size: 17, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    if let appellation = item.appellation {
                        Text(verbatim: appellation)
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                    }
                    Text(verbatim: kindLine)
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            .padding(.top, 14)

            Button {
                guard !isSaving else { return }
                isSaving = true
                Task {
                    await onConfirm()
                    isSaving = false
                }
            } label: {
                ZStack {
                    if isSaving {
                        ProgressView().tint(.white)
                    } else {
                        Text(action)
                    }
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 49)
                .background(Capsule().fill(Color(hex: 0x8B2442)))
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
            .padding(.top, 18)
            .accessibilityIdentifier("confirm-hero-favorite")
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .presentationDetents([.height(330)])
        .presentationDragIndicator(.hidden)
    }
}

#Preview("Add") {
    Color.clear.sheet(isPresented: .constant(true)) {
        FavoriteConfirmationSheet(item: DashboardPage.Content.sample.featured[2]) {}
    }
}

#Preview("Remove") {
    Color.clear.sheet(isPresented: .constant(true)) {
        FavoriteConfirmationSheet(item: DashboardPage.Content.sample.featured[0]) {}
    }
}
