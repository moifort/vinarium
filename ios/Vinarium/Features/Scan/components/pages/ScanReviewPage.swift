import SwiftUI

/// The bottle as the scan read it, to check before it is saved: drawn in its landscape as
/// on its own page, its rating, its company and its place under its name, its facts in a
/// grid where each tile corrects itself, then the impressions to write on the spot.
/// Nothing is saved until "Ajouter la bouteille".
struct ScanReviewPage: View {
    let scanResult: ScanResult
    /// Web-enriched metadata arriving asynchronously after the page opened.
    let enrichment: BeverageEnrichment?
    let isSaving: Bool
    /// Where the photo was taken; its name may arrive after the page opened.
    let initialLocation: TastingLocationDraft?
    /// The cellar the scan was opened from.
    let cellar: ScanCellar?
    let onSubmit: (ScanSubmission) async -> Void
    let onCancel: () -> Void

    /// The photo read, absent when the beverage was named in words.
    private let photo: UIImage?

    /// What was read of the bottle, before any correction.
    @State private var reading: ScanReviewDraft
    @State private var draft: ScanReviewDraft
    @State private var sheet: Sheet?
    @State private var showsAllFacts = false
    @State private var showChoices = false
    @State private var confirmsLeaving = false
    @State private var tastingHeight: CGFloat = 0
    @FocusState private var isWriting: Bool

    /// What the page leaves free under its content: the button, its fade and its margin.
    private var dockHeight: CGFloat { 34 + 57 + 6 + (draft.bottles == nil ? 28 : 0) }

    private static let tastingCard = "tasting-card"

    private enum Sheet: Identifiable {
        case details(Set<ScanReviewDraft.Field>)
        case company, giver, recommendation, location, label

        var id: String {
            switch self {
            case .details: "details"
            case .company: "company"
            case .giver: "giver"
            case .recommendation: "recommendation"
            case .location: "location"
            case .label: "label"
            }
        }
    }

    init(
        scanResult: ScanResult,
        imageData: Data?,
        enrichment: BeverageEnrichment? = nil,
        isSaving: Bool = false,
        initialLocation: TastingLocationDraft? = nil,
        cellar: ScanCellar? = nil,
        draft: ScanReviewDraft? = nil,
        onSubmit: @escaping (ScanSubmission) async -> Void,
        onCancel: @escaping () -> Void = {}
    ) {
        self.scanResult = scanResult
        self.enrichment = enrichment
        self.isSaving = isSaving
        self.initialLocation = initialLocation
        self.cellar = cellar
        self.onSubmit = onSubmit
        self.onCancel = onCancel
        photo = imageData.flatMap(UIImage.init)
        let reading = ScanReviewDraft(scanResult, location: initialLocation)
        _reading = State(initialValue: reading)
        _draft = State(initialValue: draft ?? reading)
    }

    var body: some View {
        let hero = WineDetailPage.Content.Hero.of(draft.preview(traits: scanResult.labelTraits))
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    WineHeroScene(hero: hero, height: 310, bottleHeight: 250, bottleTop: 16)
                        .overlay(alignment: .bottomTrailing) { labelButton }
                    VStack(alignment: .leading, spacing: 0) {
                        identity(hero)
                        WineHeroRating(rating: draft.rating, isFavorite: draft.favorite) { rating in
                            withAnimation(.smooth(duration: 0.2)) { draft.rating = rating }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                        if draft.isCase {
                            ScanCaseCard(bottles: draft.bottles, maxBottles: BottleScanViewModel.maxBottles) { count in
                                withAnimation(.smooth(duration: 0.25)) { draft.bottles = count }
                            }
                            .padding(.top, 20)
                        }
                        companyAndPlace
                        facts
                        tasting(hero)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 24)
                    .padding(.bottom, 24)
                    .background(
                        Color(.systemBackground),
                        in: UnevenRoundedRectangle(topLeadingRadius: 33, topTrailingRadius: 33, style: .continuous)
                    )
                    .padding(.top, -34)
                }
            }
            // The system brings the field up once, then does not follow it as it grows: from
            // the line that no longer fits, the card goes up under the bar, clear of the keyboard.
            .onChange(of: tastingHeight) {
                if isWriting {
                    withAnimation(.smooth) { proxy.scrollTo(Self.tastingCard, anchor: UnitPoint(x: 0.5, y: 0.24)) }
                }
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color(.systemBackground))
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectHidden(true, for: .top)
        .contentMargins(.bottom, dockHeight)
        .overlay {
            // Stays where it is when the keyboard rises over it: a bar that moves or leaves
            // then makes the page lose the words being typed.
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                dock
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        // Read by VoiceOver; on screen the bottle takes its place.
        .navigationTitle("Vérifier la bouteille")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(item: $sheet, content: content)
        .onChange(of: enrichment) { _, arrived in
            if let arrived { revise(reading.enriched(by: arrived)) }
        }
        .onChange(of: initialLocation) { _, location in
            var next = reading
            next.location = location
            revise(next)
        }
    }

    /// Completes the reading, and the page with it, without touching what was corrected.
    private func revise(_ next: ScanReviewDraft) {
        withAnimation(.smooth) { draft.rebase(from: reading, onto: next) }
        reading = next
    }

    // MARK: - Bar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
        ToolbarItem(placement: .cancellationAction) {
            ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) {
                if draft == reading { onCancel() } else { confirmsLeaving = true }
            }
            .confirmationDialog(
                "Quitter la vérification ?", isPresented: $confirmsLeaving, titleVisibility: .visible
            ) {
                Button("Quitter", role: .destructive, action: onCancel)
            } message: {
                Text(draft.isCase ? "La caisse ne sera pas ajoutée." : "La bouteille ne sera pas ajoutée.")
            }
        }
        ToolbarItem(placement: .primaryAction) {
            if isWriting {
                // In the bar, not above the keyboard, where it would cover the line being typed.
                ToolbarIconButton(title: "Terminé", systemImage: "checkmark") { isWriting = false }
            } else {
                WineFavoriteButton(isFavorite: draft.favorite) {
                    withAnimation(.smooth(duration: 0.2)) { draft.favorite.toggle() }
                }
            }
        }
    }

    // MARK: - Hero

    @ViewBuilder private var labelButton: some View {
        if let photo {
            Button { sheet = .label } label: {
                HStack(spacing: 6) {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 32, height: 32)
                        .clipShape(.circle)
                    Text("Étiquette")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .padding(.leading, 6)
                .padding(.trailing, 12)
                .frame(minHeight: 44)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(.black.opacity(0.35)).interactive(), in: .capsule)
            .padding(.trailing, 18)
            .padding(.bottom, 48)
            .accessibilityIdentifier("review-label-photo")
        }
    }

    private func identity(_ hero: WineDetailPage.Content.Hero) -> some View {
        Button {
            sheet = .details([.name, .producer, .vintage, .beverageType, .color, .subtype])
        } label: {
            VStack(spacing: 6) {
                Text(verbatim: draft.name)
                    .font(.system(size: 34, weight: .medium, design: .serif))
                    .tracking(-1.4)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 7) {
                    Circle()
                        .fill(hero.bottle.style.template?.swatch.map { Color(artworkHex: $0) } ?? hero.tint.swatch)
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)
                    Text(verbatim: draft.origin)
                }
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Modifier")
        .accessibilityIdentifier("review-identity")
    }

    // MARK: - Company and place

    /// Two boxes to a row, as on the wine's page. The place keeps its box while it is
    /// unknown, so nothing moves when its map arrives.
    private var companyAndPlace: some View {
        HStack(spacing: 8) {
            WineActionTile(kind: .company, people: draft.company) { sheet = .company }
            Group {
                if let place = draft.location {
                    WineLocationMap(placeName: place.placeName, latitude: place.latitude, longitude: place.longitude) {
                        sheet = .location
                    }
                } else {
                    WineActionTile(kind: .place) { sheet = .location }
                }
            }
        }
        .frame(minHeight: 112)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, -2)
        .padding(.top, 19)
    }

    // MARK: - Facts

    private var facts: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline) {
                sectionTitle("Informations")
                Spacer()
                Button { sheet = .details(Set(ScanReviewDraft.Field.allCases)) } label: {
                    Text("modifier")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.wineInk)
                        .contentShape(.rect.inset(by: -12))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("review-edit")
            }
            WineFactList(
                facts: draft.facts(all: showsAllFacts),
                onEdit: { sheet = .details(ScanReviewDraft.fields(ofFact: $0.id)) },
                disclosure: .init(isExpanded: showsAllFacts) {
                    withAnimation(.smooth) { showsAllFacts.toggle() }
                }
            )
        }
        .padding(.top, 24)
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(size: 19, weight: .semibold))
            .tracking(-0.5)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Tasting

    private func tasting(_ hero: WineDetailPage.Content.Hero) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline) {
                sectionTitle("Ma dégustation")
                Spacer()
                // Today until it is changed, so it only shows once something was said.
                if draft.hasTasting {
                    ScanTastingDate(date: $draft.tastingDate).transition(.opacity)
                }
            }
            ScanTastingCard(notes: $draft.tastingNotes, landscape: hero.photo, isWriting: $isWriting)
                .id(Self.tastingCard)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { tastingHeight = $0 }
            // Known before the bottle is ever opened, so apart from the tasting.
            HStack(spacing: 8) {
                WineActionTile(kind: .giver, people: draft.giver.map { [$0] } ?? []) { sheet = .giver }
                WineActionTile(
                    kind: .recommendation,
                    people: draft.recommender.map { [$0] } ?? [],
                    isFilled: !draft.recommendationComment.isEmpty
                ) { sheet = .recommendation }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 9)
        }
        .padding(.top, 24)
    }

    // MARK: - Dock

    private func submit(_ choice: ScanDestination) {
        Task { await onSubmit(draft.submission(choice, traits: scanResult.labelTraits)) }
    }

    private var addTitle: LocalizedStringKey {
        guard let bottles = draft.bottles else { return "Ajouter les bouteilles" }
        return bottles > 1 ? "Ajouter \(bottles) bouteilles" : "Ajouter la bouteille"
    }

    private var dialogTitle: LocalizedStringKey {
        guard let bottles = draft.bottles, bottles > 1 else { return "Ajouter cette bouteille" }
        return "Ajouter ces \(bottles) bouteilles"
    }

    private var dock: some View {
        VStack(spacing: 9) {
            if draft.bottles == nil {
                Text("Indiquez le nombre de bouteilles de la caisse")
                    .font(.subheadline)
                    .foregroundStyle(Color.scanWarning)
                    .multilineTextAlignment(.center)
            }
            addButton
        }
        .padding(.horizontal, 23)
        .padding(.top, 34)
        .padding(.bottom, 6)
        .background {
            LinearGradient(
                stops: [
                    .init(color: Color(.systemBackground).opacity(0), location: 0),
                    // Opaque from the warning down, which would otherwise lie over the facts.
                    .init(color: Color(.systemBackground), location: draft.bottles == nil ? 0.22 : 0.5),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private var addButton: some View {
        // The dialog hangs off the button that opens it, so it pops out of it rather
        // than floating mid-screen.
        Button { if cellar?.isMeantForIt == true { submit(.cellar) } else { showChoices = true } } label: {
            WorkingLabel {
                Label(addTitle, systemImage: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.35)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 57)
            .foregroundStyle(Color.wineButtonInk)
            .background(Color.wineButton, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .actionWorking(isSaving)
        .disabled(draft.bottles == nil)
        .accessibilityIdentifier("review-save-button")
        .confirmationDialog(dialogTitle, isPresented: $showChoices, titleVisibility: .visible) {
            ForEach(ScanDestination.allCases) { choice in
                Button(choice.label(in: cellar?.cellar)) { submit(choice) }
                .accessibilityIdentifier(choice.accessibilityId)
            }
        } message: {
            Text("Que veux-tu en faire ?")
        }
    }

    // MARK: - Sheets

    @ViewBuilder private func content(of sheet: Sheet) -> some View {
        switch sheet {
        case let .details(fields):
            ScanDetailsSheet(fields: fields, draft: draft, reading: reading) { corrected in
                withAnimation(.smooth) { draft = corrected }
            }
        case .company:
            WinePeopleSheet(target: .company, contacts: draft.company) { people in
                draft.company = people
                self.sheet = nil
            }
        case .giver:
            WinePeopleSheet(target: .giver, contacts: draft.giver.map { [$0] } ?? []) { people in
                draft.giver = people.first
                self.sheet = nil
            }
        case .recommendation:
            RecommendationSheet(
                initial: .init(recommenderName: draft.recommender?.name, comment: draft.recommendationComment),
                contact: draft.recommender
            ) { person, comment in
                draft.recommender = person
                draft.recommendationComment = comment ?? ""
                self.sheet = nil
            }
        case .location:
            LocationEditorSheet(initial: draft.location) { place in
                draft.location = place
                self.sheet = nil
            }
        case .label:
            if let photo { ScanLabelSheet(photo: photo) }
        }
    }
}

// MARK: - The grid

extension ScanReviewDraft.Field {
    func label(for type: BeverageType) -> String {
        switch self {
        case .name: String(localized: "Nom")
        case .beverageType: String(localized: "Type")
        case .color: String(localized: "Couleur")
        case .subtype: String(localized: "Sous-type")
        case .producer: type.producerLabel
        case .cuvee: String(localized: "Cuvée")
        case .vintage: String(localized: "Millésime")
        case .appellation: String(localized: "Appellation")
        case .region: String(localized: "Région")
        case .country: String(localized: "Pays")
        case .classification: String(localized: "Classification")
        case .grapes: String(localized: "Cépages")
        case .alcohol: String(localized: "Alcool")
        case .price: String(localized: "Prix")
        case .drinkFrom: String(localized: "À partir de")
        case .drinkUntil: String(localized: "Jusqu'à")
        }
    }
}

extension ScanReviewDraft {
    /// The tile holding both ends of the drinking window.
    private static let windowFact = "window"

    /// What a tile of the grid corrects.
    static func fields(ofFact id: String) -> Set<Field> {
        id == windowFact ? [.drinkFrom, .drinkUntil] : Set(Field.allCases.filter { "\($0)" == id })
    }

    /// The facts worth checking first, or every one of them.
    func facts(all: Bool) -> [WineFactList.Fact] {
        func fact(_ field: Field, _ value: String?, _ size: WineFactList.Size = .half) -> WineFactList.Fact {
            .init(
                title: field.label(for: beverageType),
                value: value.flatMap { $0.isEmpty ? nil : $0 },
                size: size, id: "\(field)"
            )
        }
        let type = fact(.beverageType, beverageType.label)
        let subtype = fact(.subtype, subtype?.label(for: beverageType))
        let origin = [fact(.producer, producer, .wide), fact(.region, region), fact(.country, country)]
        let figures = [
            fact(.vintage, vintage, .compact),
            fact(.alcohol, alcoholLabel, .compact),
        ] + (beverageType.showsPrice ? [fact(.price, priceLabel, .compact)] : [])
        guard isWine else { return figures + [type, subtype] + (all ? origin : []) }
        let window = WineFactList.Fact(title: String(localized: "Garde"), value: windowLabel, id: Self.windowFact)
        let first = figures + [fact(.appellation, appellation), window]
        guard all else { return first }
        return first + origin + [
            fact(.grapes, grapes, .wide),
            type, fact(.color, color.label),
            subtype, fact(.classification, classification),
            fact(.cuvee, cuvee, .wide),
        ]
    }
}

// MARK: - Preview

#Preview("Wine") {
    NavigationStack {
        ScanReviewPage(scanResult: .preview, imageData: UIImage(named: "etiquette.jpg")?.pngData(), onSubmit: { _ in })
    }
}

#Preview("Place found") {
    NavigationStack {
        ScanReviewPage(
            scanResult: .preview, imageData: nil,
            initialLocation: ScanReviewDraft.previewTasted.location, onSubmit: { _ in }
        )
    }
}

#Preview("Tasted") {
    NavigationStack {
        ScanReviewPage(scanResult: .preview, imageData: nil, draft: .previewTasted, onSubmit: { _ in })
    }
}

#Preview("Case") {
    NavigationStack {
        ScanReviewPage(scanResult: .previewCase, imageData: nil, onSubmit: { _ in })
    }
}

#Preview("Case of an unknown size") {
    NavigationStack {
        ScanReviewPage(scanResult: .previewCaseUnknown, imageData: nil, onSubmit: { _ in })
    }
}

#Preview("Beer, named in words") {
    NavigationStack {
        ScanReviewPage(scanResult: .previewBeer, imageData: nil, onSubmit: { _ in })
    }
}
