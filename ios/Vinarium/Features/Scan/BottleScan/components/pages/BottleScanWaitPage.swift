import SwiftUI

/// The time the photo is read, or the bottles are added: the landscape, the bottles once
/// they are known, and a thin bar running.
struct BottleScanWaitPage: View {
    let title: LocalizedStringKey
    /// The bottles being added; empty while the photo is read.
    let looks: [WineSheetPreview]
    /// Nil when there is no going back.
    var onClose: (() -> Void)? = nil

    private static let heroHeight: CGFloat = 447

    private var scene: WineSheetPreview {
        looks.first { $0.beverageType == .wine } ?? looks.first ?? .unknownDrink
    }

    var body: some View {
        BottleScanSheet(heroHeight: Self.heroHeight) {
            HeroLandscape(hero: .of(scene), height: Self.heroHeight)
                .overlay(alignment: .bottom) {
                    ScannedBottleStack(looks: looks, height: 165).padding(.bottom, 46)
                }
        } content: {
            VStack(spacing: 28) {
                BottleScanSheetTitle(title)
                WineProgressBar()
            }
        } dock: {}
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
            if let onClose {
                ToolbarItem(placement: .cancellationAction) {
                    ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel, action: onClose)
                }
            }
        }
    }
}

/// A thin bar whose wine red part goes back and forth while something runs.
private struct WineProgressBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAhead = false

    var body: some View {
        Capsule()
            .fill(Color(.secondarySystemBackground))
            .overlay(alignment: isAhead ? .trailing : .leading) {
                Capsule().fill(Color.wineInk).frame(width: 90)
            }
            .frame(width: 200, height: 4)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { isAhead = true }
            }
            .accessibilityLabel("Chargement")
    }
}

#Preview("Lecture") {
    NavigationStack { BottleScanWaitPage(title: "Lecture des étiquettes", looks: [], onClose: {}) }
}

#Preview("Ajout") {
    NavigationStack { BottleScanWaitPage(title: "Ajout en cours", looks: DetectedWine.mixed.map(\.look)) }
}
