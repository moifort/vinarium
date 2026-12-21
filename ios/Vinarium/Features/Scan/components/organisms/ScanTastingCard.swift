import SwiftUI

/// The bottle's first tasting, written straight on a card over its own landscape: the
/// stars, the impressions, who was there and where. The date only shows once something
/// was said, today until it is changed.
struct ScanTastingCard: View {
    @Binding var draft: ScanReviewDraft
    let landscape: BeverageArtwork.Landscape?
    let isWriting: FocusState<Bool>.Binding
    let onCompany: () -> Void
    let onLocation: () -> Void

    /// The star under the finger while it slides across the row.
    @State private var draggedStars: Int?
    @State private var showsCalendar = false

    private static let ink = Color(light: 0x6E233C, dark: 0xFFE4EB)
    private static let hint = Color(light: 0x805765, dark: 0xD2AEBA)
    private static let star = Color(light: 0xA56174, dark: 0xC792A4)
    private static let starLit = Color(light: 0x922345, dark: 0xFF789B)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    stars
                    Spacer(minLength: 8)
                    date
                }
                VStack(alignment: .leading, spacing: 0) {
                    stars
                    date
                }
            }
            impressions
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { pills }
                VStack(alignment: .leading, spacing: 8) { pills }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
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

    // MARK: - Stars and date

    private var stars: some View {
        let shown = draggedStars ?? draft.rating
        return HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= shown ? "star.fill" : "star")
                    .font(.system(size: 24))
                    .foregroundStyle(star <= shown ? Self.starLit : Self.star)
                    .frame(width: 38, height: 44)
            }
        }
        .starRatingInput(
            rating: draft.rating,
            onPreview: { draggedStars = $0 },
            onCommit: { rate($0) }
        )
        // The first star lines up with the text under it.
        .padding(.leading, -7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Note : \(draft.rating) sur \(5)"))
        .accessibilityIdentifier("review-rating")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: rate(min(draft.rating + 1, 5))
            case .decrement: rate(max(draft.rating - 1, 0))
            @unknown default: break
            }
        }
    }

    private func rate(_ rating: Int) {
        withAnimation(.smooth(duration: 0.2)) { draft.rating = rating }
    }

    @ViewBuilder private var date: some View {
        if draft.hasTasting {
            Button { showsCalendar = true } label: {
                Label {
                    if Calendar.current.isDateInToday(draft.tastingDate) {
                        Text("Aujourd'hui")
                    } else {
                        Text(draft.tastingDate, format: .dateTime.day().month(.abbreviated).year())
                    }
                } icon: {
                    Image(systemName: "calendar")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Self.ink)
                .fixedSize()
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Dégustée le")
            .accessibilityIdentifier("review-tasting-date")
            .popover(isPresented: $showsCalendar) {
                DatePicker("Dégustée le", selection: $draft.tastingDate, in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(Color.wineInk)
                    .frame(width: 320)
                    .padding(12)
                    .presentationCompactAdaptation(.popover)
            }
            .transition(.opacity)
        }
    }

    // MARK: - Words

    private var impressions: some View {
        TextField(
            "Mes impressions",
            text: $draft.tastingNotes,
            prompt: Text("\(Image(systemName: "pencil")) Qu'en as-tu pensé ?").foregroundStyle(Self.hint),
            axis: .vertical
        )
        .lineLimit(2...8)
        .focused(isWriting)
        .tint(Color.wineInk)
        .accessibilityIdentifier("review-notes-field")
    }

    // MARK: - Company and place

    @ViewBuilder private var pills: some View {
        Button(action: onCompany) {
            pill {
                if draft.company.isEmpty {
                    Image(systemName: "person.2")
                    Text("Avec qui ?")
                } else {
                    CompanionAvatars(people: draft.company, size: 28, border: .white)
                        .padding(.leading, -7)
                    Text(verbatim: draft.company.firstNames)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("review-company")
        Button(action: onLocation) {
            pill {
                Image("place.fill")
                if let place { Text(verbatim: place) } else { Text("Où ?") }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("review-location")
    }

    /// The place's name, or its coordinates until it is known, as the wine's page writes it.
    private var place: String? {
        guard let location = draft.location else { return nil }
        if let name = location.placeName, !name.isEmpty { return name }
        return String(format: "%.4f, %.4f", location.latitude, location.longitude)
    }

    private func pill(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 6, content: content)
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(Self.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(Color(light: 0xFFFFFF, dark: 0x321C25).opacity(0.78), in: .capsule)
            .overlay { Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 1) }
            .contentShape(.capsule)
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
    @Previewable @State var draft = ScanReviewDraft.preview
    @Previewable @FocusState var isWriting: Bool
    ScanTastingCard(
        draft: $draft, landscape: VineyardAtlas.photo(beverageType: .wine, country: "France", appellation: nil, region: "Languedoc"),
        isWriting: $isWriting, onCompany: {}, onLocation: {}
    )
    .padding(24)
}

#Preview("Written") {
    @Previewable @State var draft = ScanReviewDraft.previewTasted
    @Previewable @FocusState var isWriting: Bool
    ScanTastingCard(
        draft: $draft, landscape: VineyardAtlas.photo(beverageType: .wine, country: "France", appellation: nil, region: "Languedoc"),
        isWriting: $isWriting, onCompany: {}, onLocation: {}
    )
    .padding(24)
}
