import SwiftUI

/// The photo gave nothing: no label on it, or no answer about it.
struct BottleScanFailurePage: View {
    enum Reason {
        /// The photo was read and shows no label.
        case noLabel
        /// The photo could not be read: the same one can be sent again.
        case unread
    }

    enum Action { case retry, retake, close }

    let reason: Reason
    let onAction: (Action) -> Void

    private static let heroHeight: CGFloat = 300

    private var title: LocalizedStringKey {
        switch reason {
        case .noLabel: "Aucune étiquette détectée"
        case .unread: "Lecture impossible"
        }
    }

    var body: some View {
        BottleScanSheet(heroHeight: Self.heroHeight) {
            HeroLandscape(hero: .of(.unknownDrink), height: Self.heroHeight)
        } content: {
            VStack(spacing: 14) {
                Image(systemName: "photo")
                    .font(.system(size: 42))
                    .foregroundStyle(Color.wineInk)
                    .padding(.top, 14)
                    .accessibilityHidden(true)
                BottleScanSheetTitle(title)
                Text(reason == .noLabel
                    ? "De plus près, étiquettes tournées vers l'appareil, la lecture réussit mieux."
                    : "La photo n'a pas pu être analysée. Elle peut être relue sans la reprendre.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 300)
            }
        } dock: {
            switch reason {
            case .noLabel:
                BottleScanDock(title: "Reprendre la photo", id: "bottle-scan-retake") { onAction(.retake) }
            case .unread:
                BottleScanDock(
                    title: "Réessayer", id: "bottle-scan-retry",
                    link: .init(title: "Reprendre la photo", id: "bottle-scan-retake") { onAction(.retake) }
                ) { onAction(.retry) }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
            ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) { onAction(.close) }
            }
        }
    }
}

#Preview("Aucune étiquette") {
    NavigationStack { BottleScanFailurePage(reason: .noLabel, onAction: { _ in }) }
}

#Preview("Lecture impossible") {
    NavigationStack { BottleScanFailurePage(reason: .unread, onAction: { _ in }) }
}
