import SwiftUI

/// What was thought of the bottle, written straight on a card over its own landscape.
struct ScanTastingCard: View {
    @Binding var notes: String
    let landscape: BeverageArtwork.Landscape?
    let isWriting: FocusState<Bool>.Binding

    var body: some View {
        TextField(
            "Mes impressions",
            text: $notes,
            prompt: Text("\(Image(systemName: "pencil")) Qu'en as-tu pensé ?")
                .foregroundStyle(Color(light: 0x805765, dark: 0xD2AEBA)),
            axis: .vertical
        )
        .lineLimit(2...8)
        .focused(isWriting)
        .tint(Color.wineInk)
        .accessibilityIdentifier("review-notes-field")
        .padding(16)
        .background { ground }
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
    }

    private var ground: some View {
        LinearGradient(
            colors: [Color(light: 0xFBF2F5, dark: 0x341C26), Color(light: 0xF7E6EA, dark: 0x27161D)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .overlay { LandscapeWash(entry: landscape) }
    }
}

/// The landscape in one faint tone, rising from the foot of a card.
private struct LandscapeWash: View {
    let entry: BeverageArtwork.Landscape?

    @Environment(\.colorScheme) private var colorScheme
    @State private var image: UIImage?

    var body: some View {
        let dark = colorScheme == .dark
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .grayscale(1)
                        .brightness(dark ? -0.2 : 0)
                }
            }
            .clipped()
            .mask {
                LinearGradient(
                    stops: [.init(color: .clear, location: 0.25), .init(color: .black, location: 1)],
                    startPoint: .top, endPoint: .bottom
                )
            }
            .opacity(dark ? 0.35 : 0.27)
            .blendMode(dark ? .screen : .multiply)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task(id: entry?.file) {
                guard let entry else { image = nil; return }
                image = await VineyardPhotoLibrary.shared.image(for: entry)
            }
    }
}

#Preview("Empty") {
    @Previewable @State var notes = ""
    @Previewable @FocusState var isWriting: Bool
    ScanTastingCard(
        notes: $notes, landscape: VineyardAtlas.photo(beverageType: .wine, country: "France", appellation: nil, region: "Languedoc"),
        isWriting: $isWriting
    )
    .padding(24)
}

#Preview("Written") {
    @Previewable @State var notes = ScanReviewDraft.previewTasted.tastingNotes
    @Previewable @FocusState var isWriting: Bool
    ScanTastingCard(
        notes: $notes, landscape: VineyardAtlas.photo(beverageType: .wine, country: "France", appellation: nil, region: "Languedoc"),
        isWriting: $isWriting
    )
    .padding(24)
}
