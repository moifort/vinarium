import SwiftUI

struct ScanReviewPage: View {
    let scanResult: ScanResult
    /// The photo read, absent when the beverage was named in words.
    let imageData: Data?
    /// Web-enriched metadata arriving asynchronously after the form opened.
    var enrichment: BeverageEnrichment? = nil
    var isSaving: Bool = false
    let onSubmit: (ScanSubmission) async -> Void
    let onCancel: () -> Void

    private let initialSubtype: BeverageSubtype?
    private let initialRegion: String
    private let initialCountry: String
    private let initialClassification: String
    private let initialAppellation: String
    private let initialGrapeVarieties: String
    private let initialDrinkFrom: String
    private let initialDrinkUntil: String

    @State private var showLocationEditor = false
    @State private var showChoices = false
    @State private var name: String
    @State private var beverageType: BeverageType
    @State private var color: WineColor
    @State private var subtype: BeverageSubtype?
    @State private var alcoholContent: String
    @State private var domain: String
    @State private var vintage: String
    @State private var appellation: String
    @State private var cuvee: String
    @State private var region: String
    @State private var country: String
    @State private var grapeVarieties: String
    @State private var classification: String
    @State private var estimatedPrice: String
    @State private var drinkFrom: String
    @State private var drinkUntil: String
    @State private var peoplePhotos = WineContactPhotos()
    @State private var giftedBy = ""
    @State private var showGiftedByPicker = false
    @State private var location: TastingLocationDraft?

    // Optional tasting / recommendation fields, all editable inline.
    @State private var favorite = false
    @State private var rating = 0
    @State private var tastingDate = Date()
    @State private var contacts: [TastingCompanion] = []
    @State private var tastingNotes = ""
    @State private var recommenderName = ""
    @State private var recommendationComment = ""
    @State private var showContactPicker = false
    @State private var showRecommenderPicker = false

    init(
        scanResult: ScanResult,
        imageData: Data?,
        enrichment: BeverageEnrichment? = nil,
        isSaving: Bool = false,
        initialLocation: TastingLocationDraft? = nil,
        onSubmit: @escaping (ScanSubmission) async -> Void,
        onCancel: @escaping () -> Void = {}
    ) {
        self.scanResult = scanResult
        self.imageData = imageData
        self.enrichment = enrichment
        self.isSaving = isSaving
        self.onSubmit = onSubmit
        self.onCancel = onCancel
        let resolvedSubtype = scanResult.subtype.flatMap { s in
            BeverageSubtype.allowed(for: scanResult.beverageType).contains(s) ? s : nil
        }
        let resolvedAppellation = scanResult.appellation ?? ""
        let resolvedRegion = scanResult.region ?? ""
        let resolvedCountry = scanResult.country ?? ""
        let resolvedClassification = scanResult.classification ?? ""
        let resolvedGrapes = scanResult.grapeVarieties.joined(separator: ", ")
        let resolvedDrinkFrom = scanResult.drinkFrom.map(String.init) ?? ""
        let resolvedDrinkUntil = scanResult.drinkUntil.map(String.init) ?? ""

        self.initialSubtype = resolvedSubtype
        self.initialAppellation = resolvedAppellation
        self.initialRegion = resolvedRegion
        self.initialCountry = resolvedCountry
        self.initialClassification = resolvedClassification
        self.initialGrapeVarieties = resolvedGrapes
        self.initialDrinkFrom = resolvedDrinkFrom
        self.initialDrinkUntil = resolvedDrinkUntil

        _name = State(initialValue: scanResult.name)
        _beverageType = State(initialValue: scanResult.beverageType)
        _color = State(initialValue: scanResult.color ?? .red)
        // The server already guarantees the scan's type/subtype consistency, but
        // filtering again is cheap: a subtype the picker does not know would make the
        // selection silently empty.
        _subtype = State(initialValue: resolvedSubtype)
        _alcoholContent = State(initialValue: scanResult.alcoholContent.map { String(format: "%.1f", $0) } ?? "")
        _domain = State(initialValue: scanResult.domain ?? "")
        _vintage = State(initialValue: scanResult.vintage.map(String.init) ?? "")
        _appellation = State(initialValue: resolvedAppellation)
        _cuvee = State(initialValue: scanResult.cuvee ?? "")
        _region = State(initialValue: resolvedRegion)
        _country = State(initialValue: resolvedCountry)
        _grapeVarieties = State(initialValue: resolvedGrapes)
        _classification = State(initialValue: resolvedClassification)
        _estimatedPrice = State(initialValue: scanResult.estimatedPrice.map(Money.editableTextFromEur) ?? "")
        _drinkFrom = State(initialValue: resolvedDrinkFrom)
        _drinkUntil = State(initialValue: resolvedDrinkUntil)
        _location = State(initialValue: initialLocation)
    }

    private var isWine: Bool { beverageType == .wine }

    var body: some View {
        Form {
            photoSection
            mainInfoSection
            if isWine { originSection }
            tastingSection
            detailsSection
            if isWine { gardeSection }
            giftedBySection
            conseilSection
            locationSection
        }
        .navigationTitle("Vérifier la bouteille")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) { onCancel() }
            }

            ToolbarItem(placement: .primaryAction) {
                if isSaving {
                    ProgressView()
                } else {
                    // The dialog hangs off the button that opens it, not off the
                    // page: that is what makes it pop out of the "+" icon the way
                    // the detail page's removal dialog pops out of its own button.
                    // Attached to the `Form`, it floats mid-screen instead, with a
                    // beak pointing at nothing.
                    ToolbarIconButton(title: "Ajouter", systemImage: "plus") { showChoices = true }
                        .accessibilityIdentifier("review-save-button")
                        .confirmationDialog(
                            "Ajouter cette bouteille",
                            isPresented: $showChoices,
                            titleVisibility: .visible
                        ) {
                            ForEach(ScanDestination.allCases) { choice in
                                Button(choice.label) { Task { await submit(choice) } }
                                    .accessibilityIdentifier(choice.accessibilityId)
                            }
                        } message: {
                            Text("Que veux-tu en faire ?")
                        }
                }
            }
        }
        .sheet(isPresented: $showGiftedByPicker) {
            ContactPicker(includeThumbnail: true) { contact in
                giftedBy = contact.name
                peoplePhotos.giver = contact
            }
        }
        .sheet(isPresented: $showContactPicker) {
            ContactPicker(includeThumbnail: true) { contact in
                contacts.select(contact)
            }
        }
        .sheet(isPresented: $showRecommenderPicker) {
            ContactPicker(includeThumbnail: true) { contact in
                recommenderName = contact.name
                peoplePhotos.recommender = contact
            }
        }
        .sheet(isPresented: $showLocationEditor) {
            LocationEditorSheet(initial: location) { draft in
                location = draft
                showLocationEditor = false
            }
        }
        .onChange(of: enrichment) { _, arrived in
            guard let arrived else { return }
            applyEnrichment(arrived)
        }
    }

    /// Merges asynchronous web-search metadata without overwriting anything the
    /// user edited or facts already read off the label / user note.
    private func applyEnrichment(_ enriched: BeverageEnrichment) {
        if domain.isEmpty, let value = enriched.domain, !value.isEmpty {
            domain = value
        }
        if cuvee.isEmpty, let value = enriched.cuvee, !value.isEmpty {
            cuvee = value
        }
        if alcoholContent.isEmpty, let value = enriched.alcoholContent {
            alcoholContent = String(format: "%.1f", value)
        }
        if estimatedPrice.isEmpty, let value = enriched.estimatedPrice {
            estimatedPrice = Money.editableTextFromEur(value)
        }
        if subtype == initialSubtype,
           let value = enriched.subtype,
           BeverageSubtype.allowed(for: beverageType).contains(value) {
            subtype = value
        }
        if appellation == initialAppellation, let value = enriched.appellation, !value.isEmpty {
            appellation = value
        }
        if region == initialRegion, let value = enriched.region, !value.isEmpty {
            region = value
        }
        if country == initialCountry, let value = enriched.country, !value.isEmpty {
            country = value
        }
        if classification == initialClassification, let value = enriched.classification, !value.isEmpty {
            classification = value
        }
        if grapeVarieties == initialGrapeVarieties, !enriched.grapeVarieties.isEmpty {
            grapeVarieties = enriched.grapeVarieties.joined(separator: ", ")
        }
        if drinkFrom == initialDrinkFrom, let value = enriched.drinkFrom {
            drinkFrom = String(value)
        }
        if drinkUntil == initialDrinkUntil, let value = enriched.drinkUntil {
            drinkUntil = String(value)
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var photoSection: some View {
        if let imageData, let uiImage = UIImage(data: imageData) {
            Section {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 200)
                    .frame(maxWidth: .infinity)
                    .clipShape(.rect(cornerRadius: 12))
            }
        }
    }

    private var mainInfoSection: some View {
        Section {
            LabeledContent {
                TextField("Nom", text: $name)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("review-name-field")
            } label: {
                Label("Nom", systemImage: "wineglass")
            }

            Picker(selection: $beverageType) {
                ForEach(BeverageType.allCases) { type in
                    Text(type.label).tag(type)
                }
            } label: {
                Label("Type", systemImage: "square.grid.2x2")
            }
            .accessibilityIdentifier("review-beverage-type-picker")

            if isWine {
                Picker(selection: $color) {
                    ForEach(WineColor.allCases) { c in
                        Text(c.label).tag(c)
                    }
                } label: {
                    Label("Couleur", systemImage: "paintpalette")
                }
            }

            Picker(selection: $subtype) {
                Text("—").tag(BeverageSubtype?.none)
                ForEach(BeverageSubtype.allowed(for: beverageType)) { s in
                    Text(s.label(for: beverageType)).tag(BeverageSubtype?.some(s))
                }
            } label: {
                Label("Sous-type", systemImage: "tag")
            }
            .onChange(of: beverageType) {
                // A subtype inherited from another beverage type no longer makes sense.
                if let current = subtype,
                   !BeverageSubtype.allowed(for: beverageType).contains(current) {
                    subtype = nil
                }
            }

            LabeledContent {
                TextField(beverageType.producerLabel, text: $domain)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label(beverageType.producerLabel, systemImage: "building.2")
            }

            if isWine {
                LabeledContent {
                    TextField("Cuvée", text: $cuvee)
                        .multilineTextAlignment(.trailing)
                } label: {
                    Label("Cuvée", systemImage: "signature")
                }
            }

            LabeledContent {
                TextField("Année", text: $vintage)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label("Millésime", systemImage: "calendar")
            }
        } header: {
            Text("Informations principales")
        }
    }

    private var originSection: some View {
        Section {
            LabeledContent {
                TextField("Appellation", text: $appellation)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label("Appellation", systemImage: "seal")
            }

            LabeledContent {
                TextField("Région", text: $region)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label("Région", systemImage: "map")
            }

            LabeledContent {
                TextField("Pays", text: $country)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label("Pays", systemImage: "globe.europe.africa")
            }

            LabeledContent {
                TextField("Classification", text: $classification)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label("Classification", systemImage: "rosette")
            }
        } header: {
            Text("Origine")
        }
    }

    private var tastingSection: some View {
        Section {
            Toggle(isOn: $favorite) {
                Label("Favori", systemImage: favorite ? "heart.fill" : "heart")
                    .foregroundStyle(favorite ? .red : .primary)
            }
            .accessibilityIdentifier("review-favorite-toggle")

            VStack(alignment: .leading, spacing: 8) {
                Label("Note", systemImage: "star")
                    .foregroundStyle(.secondary)
                InteractiveStarRating(rating: $rating)
            }
            .padding(.vertical, 4)

            tastingDateRow
            contactsRows
            tastingNotesField
        } header: {
            Text("Dégustation")
        } footer: {
            Text("Un cœur pour vos coups de cœur, des étoiles pour la note — les deux sont indépendants.")
        }
    }

    private var tastingDateRow: some View {
        HStack {
            Label("Date", systemImage: "calendar")
            Spacer()
            DatePicker("", selection: $tastingDate, in: ...Date(), displayedComponents: .date)
                .labelsHidden()
        }
    }

    @ViewBuilder
    private var contactsRows: some View {
        HStack {
            Label("Avec", systemImage: "person.2")
            Spacer()
            Button {
                showContactPicker = true
            } label: {
                Label("Ajouter", systemImage: "plus.circle")
                    .font(.subheadline)
            }
        }
        ForEach(contacts, id: \.name) { contact in
            HStack {
                Text(verbatim: contact.name)
                Spacer()
                Button {
                    contacts.removeAll { $0 == contact }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var tastingNotesField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Commentaires", systemImage: "text.quote")
                .foregroundStyle(.secondary)
            TextField("Vos impressions, arômes, accords...", text: $tastingNotes, axis: .vertical)
                .lineLimit(3...6)
        }
        .padding(.vertical, 4)
    }

    private var conseilSection: some View {
        Section {
            HStack {
                Label("Conseillé par", systemImage: "person.badge.star")
                TextField("Nom", text: $recommenderName)
                    .textInputAutocapitalization(.words)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("review-recommender-field")
                Button {
                    showRecommenderPicker = true
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.title2)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 8) {
                Label("Commentaires", systemImage: "text.quote")
                    .foregroundStyle(.secondary)
                TextField("Pourquoi ce conseil ?", text: $recommendationComment, axis: .vertical)
                    .lineLimit(3...6)
            }
            .padding(.vertical, 4)
        } header: {
            Text("Conseil")
        }
    }

    private var locationSection: some View {
        LocationSection(
            placeName: location?.placeName,
            latitude: location?.latitude,
            longitude: location?.longitude,
            onTap: { showLocationEditor = true }
        )
    }

    private var detailsSection: some View {
        Section {
            if isWine {
                LabeledContent {
                    TextField("Cépages", text: $grapeVarieties)
                        .multilineTextAlignment(.trailing)
                } label: {
                    Label("Cépages", systemImage: "leaf")
                }
            }

            LabeledContent {
                HStack(spacing: 4) {
                    TextField("0", text: $alcoholContent)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                    Text("% vol")
                        .foregroundStyle(.secondary)
                }
            } label: {
                Label("Degré", systemImage: "percent")
            }

            LabeledContent {
                HStack(spacing: 4) {
                    TextField("0", text: $estimatedPrice)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("review-price-field")
                    Text(Money.displayCurrencySymbol)
                        .foregroundStyle(.secondary)
                }
            } label: {
                Label("Prix", systemImage: "eurosign.circle")
            }
        } header: {
            Text("Détails")
        }
    }

    private var gardeSection: some View {
        Section {
            LabeledContent {
                TextField("Année", text: $drinkFrom)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label("À partir de", systemImage: "hourglass.bottomhalf.filled")
            }

            LabeledContent {
                TextField("Année", text: $drinkUntil)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
            } label: {
                Label("Jusqu'à", systemImage: "hourglass.tophalf.filled")
            }
        } header: {
            Text("Garde")
        }
    }

    private var giftedBySection: some View {
        Section {
            HStack {
                Label("Offert par", systemImage: "gift")
                TextField("Nom", text: $giftedBy)
                    .textInputAutocapitalization(.words)
                    .multilineTextAlignment(.trailing)
                Button {
                    showGiftedByPicker = true
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.title2)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Cadeau")
        }
    }

    // MARK: - Actions

    private func submit(_ choice: ScanDestination) async {
        let submission = ScanSubmission(
            request: buildRequest(),
            peoplePhotos: peoplePhotos.matching(giver: giftedBy, recommender: recommenderName),
            choice: choice,
            favorite: favorite,
            rating: rating,
            tastingDate: tastingDate,
            contacts: contacts,
            tastingNotes: tastingNotes.isEmpty ? nil : tastingNotes,
            recommenderName: recommenderName.isEmpty ? nil : recommenderName,
            recommendationComment: recommendationComment.isEmpty ? nil : recommendationComment
        )
        await onSubmit(submission)
    }

    private func buildRequest() -> CreateWineRequest {
        let varieties = grapeVarieties
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        return CreateWineRequest(
            name: name,
            beverageType: beverageType,
            color: isWine ? color : nil,
            subtype: subtype,
            domain: domain.isEmpty ? nil : domain,
            vintage: Int(vintage),
            appellation: isWine && !appellation.isEmpty ? appellation : nil,
            cuvee: isWine && !cuvee.isEmpty ? cuvee : nil,
            region: region.isEmpty ? nil : region,
            country: country.isEmpty ? nil : country,
            grapeVarieties: isWine && !varieties.isEmpty ? varieties : nil,
            alcoholContent: Double(alcoholContent.replacingOccurrences(of: ",", with: ".")),
            classification: isWine && !classification.isEmpty ? classification : nil,
            // Shown and typed in the display currency; store euros.
            purchasePrice: Money.number(estimatedPrice).map(Money.toEur),
            drinkFrom: isWine ? Int(drinkFrom) : nil,
            drinkUntil: isWine ? Int(drinkUntil) : nil,
            giftedBy: giftedBy.isEmpty ? nil : giftedBy,
            latitude: location?.latitude,
            longitude: location?.longitude,
            placeName: location?.placeName,
            labelTraits: scanResult.labelTraits
        )
    }
}

// MARK: - Preview

private let mockImageData: Data = {
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 300))
    let image = renderer.image { ctx in
        let colors = [UIColor(red: 0.5, green: 0.05, blue: 0.1, alpha: 1).cgColor,
                      UIColor(red: 0.3, green: 0.02, blue: 0.05, alpha: 1).cgColor]
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: colors as CFArray,
                                  locations: [0, 1])!
        ctx.cgContext.drawLinearGradient(gradient,
                                        start: .zero,
                                        end: CGPoint(x: 0, y: 300),
                                        options: [])
    }
    return image.jpegData(compressionQuality: 0.8) ?? Data()
}()

#Preview("Wine") {
    let mockScanResult = ScanResult(
        recognized: true,
        name: "Château Margaux",
        beverageType: .wine,
        domain: "Château Margaux",
        vintage: 2018,
        appellation: "Margaux",
        cuvee: "Pavillon Rouge",
        region: "Bordeaux",
        country: "France",
        color: .red,
        subtype: nil,
        grapeVarieties: ["Cabernet Sauvignon", "Merlot", "Petit Verdot"],
        alcoholContent: 13.5,
        classification: "1er Grand Cru Classé",
        drinkFrom: 2025,
        drinkUntil: 2045,
        estimatedPrice: 650
    )

    NavigationStack {
        ScanReviewPage(
            scanResult: mockScanResult,
            imageData: mockImageData,
            onSubmit: { _ in }
        )
    }
}

#Preview("Beer") {
    let mockScanResult = ScanResult(
        recognized: true,
        name: "La Chouffe",
        beverageType: .beer,
        domain: "Brasserie d'Achouffe",
        vintage: nil,
        appellation: nil,
        cuvee: nil,
        region: "Wallonie",
        country: "Belgique",
        color: nil,
        subtype: .blonde,
        grapeVarieties: [],
        alcoholContent: 8,
        classification: nil,
        drinkFrom: nil,
        drinkUntil: nil,
        estimatedPrice: 3
    )

    NavigationStack {
        ScanReviewPage(
            scanResult: mockScanResult,
            imageData: mockImageData,
            onSubmit: { _ in }
        )
    }
}
