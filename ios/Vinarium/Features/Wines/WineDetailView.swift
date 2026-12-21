import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct WineDetailView: View {
    let wineId: String
    /// What the tapped row knew of the wine: the hero is drawn from it at once,
    /// the rest of the sheet settles in when the wine answers.
    var preview: WineSheetPreview?
    var onRemoved: (() -> Void)?
    var onUpdated: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var detail: UserWineDetail?
    @State private var isLoading: Bool
    @State private var isRefreshing = false
    @State private var detailRevision = 0
    @State private var error: String?
    @State private var showConsumption = false
    @State private var showRemovalChoice = false
    @State private var showGift = false
    @State private var showDeleteConfirmation = false
    @State private var showPlacement = false
    @State private var showMove = false
    @State private var pendingFavorite: Bool?
    @State private var pendingRating: Int?
    @State private var showRecommendation = false
    @State private var companionPhotos: [String: Data] = [:]
    @State private var peoplePhotos = WineContactPhotos()
    private let photoCache = CompanionPhotoCache()
    @State private var peopleTarget: WinePeopleSheet.Target?
    @State private var isEditing = false
    @State private var showLocationEditor = false
    @State private var showLocationMap = false
    @State private var adjustFromMap = false
    /// The household's cellars, to name the bottle's one once there are several.
    @State private var cellars: [CellarSummary]
    /// Cached mapped page content so opening sheets or menus does not re-run
    /// date formatting, timeline assembly and region matching on every body pass.
    @State private var mappedContent: WineDetailPage.Content?
    @State private var sheetError = ErrorPresenter()
    @State private var actionError = ErrorPresenter()
    @State private var showAttachmentChoice = false
    @State private var pendingAttachmentSource: AttachmentSource?
    @State private var showCamera = false
    @State private var showPhotoPicker = false
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isUploadingAttachment = false
    @State private var addedAttachmentID: String?
    @State private var previewedFile: PreviewedFile?
    @State private var attachmentError = ErrorPresenter()

    init(
        wineId: String,
        preview: WineSheetPreview? = nil,
        onRemoved: (() -> Void)? = nil,
        onUpdated: (() -> Void)? = nil
    ) {
        self.wineId = wineId
        self.preview = preview
        self.onRemoved = onRemoved
        self.onUpdated = onUpdated
        if let cached = WineDetailCache.shared.entry(for: wineId) {
            _detail = State(initialValue: cached.detail)
            _cellars = State(initialValue: cached.cellars)
            _isLoading = State(initialValue: false)
            _mappedContent = State(
                initialValue: Self.mapContent(cached.detail, cellars: cached.cellars, isUploadingAttachment: false)
            )
        } else {
            let cachedCellars = WineDetailCache.shared.latestCellars
            _detail = State(initialValue: nil)
            _cellars = State(initialValue: cachedCellars)
            _isLoading = State(initialValue: true)
            _mappedContent = State(initialValue: preview.map { Self.previewContent($0, cellars: cachedCellars) })
        }
    }

    // Show the tap immediately. The cached wine stays authoritative on failure.
    private var displayedContent: WineDetailPage.Content? {
        guard var content = mappedContent else { return nil }
        if let pendingFavorite { content.hero.isFavorite = pendingFavorite }
        if let pendingRating { content.hero.rating = pendingRating }
        return content
    }

    /// The heart and the stars answer at once and save behind the page.
    private var isSavingInPlace: Bool { pendingFavorite != nil || pendingRating != nil }

    private var showsLoadingScrim: Bool {
        isRefreshing || (actionError.isRunning && !isSavingInPlace)
    }

    var body: some View {
        Group {
            // One page from the first frame: the hero the row knew, then the whole
            // wine once it answers, so the rest settles in under the same hero.
            if let content = displayedContent {
                WineDetailPage(
                    content: content,
                    onAction: handle,
                    onRefresh: { await loadData(showScrim: true) },
                    onSaveComment: saveComment
                )
            } else if isLoading {
                LoadingStateView()
            } else if error != nil {
                // Nothing shows, and a pull tries again.
                PullToRefreshSpace()
                    .refreshable { await loadData(showScrim: true) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // The page is the bottle's alone: its actions stand at the foot where the
        // tabs would be.
        .toolbar(.hidden, for: .tabBar)
        .toolbar { readToolbar }
        .confirmationDialog(
            "Sortir de la cave",
            isPresented: $showRemovalChoice,
            titleVisibility: .visible
        ) {
            Button("Consommer") { showConsumption = true }
                .accessibilityIdentifier("choice-consume")
            Button("Offrir") { showGift = true }
                .accessibilityIdentifier("choice-gift")
        } message: {
            Text("Comment souhaitez-vous sortir ce vin ?")
        }
        // The heart and the stars give immediate feedback. Other actions use the loading scrim.
        .overlay {
            if showsLoadingScrim {
                ZStack {
                    Color.black.opacity(0.1).ignoresSafeArea()
                    ProgressView()
                }
            }
        }
        .disabled(showsLoadingScrim)
        .errorAlert(actionError)
        .errorAlert(attachmentError)
        .attachmentPickers(
            showChoice: $showAttachmentChoice,
            pendingSource: $pendingAttachmentSource,
            showCamera: $showCamera,
            showPhotoPicker: $showPhotoPicker,
            pickedPhoto: $pickedPhoto,
            showFileImporter: $showFileImporter,
            onImage: { image in Task { await upload(image) } },
            onFile: { url in Task { await upload(fileAt: url) } },
            onFailure: { message in error = message }
        )
        .fullScreenCover(item: $previewedFile) { file in
            NavigationStack {
                DocumentPreview(url: file.url)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            ToolbarIconButton(
                                title: "Fermer",
                                systemImage: "xmark",
                                role: .cancel
                            ) { previewedFile = nil }
                        }
                    }
            }
        }
        .task {
            // Read local companion portraits and fetch the fresh wine detail in parallel
            // so the network request never waits behind local disk I/O.
            async let photosTask = photoCache.read(for: wineId)
            async let peopleTask = photoCache.readPeople(for: wineId)
            async let dataTask: Void = loadData(showScrim: false)

            let loadedPhotos = await photosTask
            let loadedPeople = await peopleTask
            if loadedPhotos != companionPhotos || loadedPeople != peoplePhotos {
                companionPhotos = loadedPhotos
                peoplePhotos = loadedPeople
                rebuildContent()
            }
            await dataTask
        }
        // Editing is a task, so a sheet over the page, as Shiori edits a book.
        .sheet(isPresented: $isEditing) {
            if let detail {
                NavigationStack {
                    WineEditForm(
                        initial: Self.editFields(from: detail, photos: companionPhotos),
                        peoplePhotos: peoplePhotos,
                        onSave: { submission in
                            let saved = try await save(submission, of: detail)
                            await savePhotos(submission.tasting.contacts)
                            await savePeople(submission.peoplePhotos, for: saved)
                            applyDetail(saved)
                            isEditing = false
                            onUpdated?()
                        },
                        onCancel: { isEditing = false }
                    )
                }
            }
        }
        .sheet(isPresented: $showConsumption) {
            if let detail {
                ConsumptionSheet(contacts: mappedContent?.consumption?.contacts ?? []) { date, rating, notes, contacts in
                    await sheetError.run {
                        _ = try await CellarAPI.remove(
                            wineId: detail.id,
                            consumedDate: GraphQLHelpers.formatISO8601(date),
                            rating: rating,
                            tastingNotes: notes,
                            contacts: contacts.names
                        )
                        await savePhotos(contacts)
                    } onSuccess: {
                        WineDetailCache.shared.remove(id: detail.id)
                        showConsumption = false
                        dismiss()
                        onRemoved?()
                    }
                }
                .errorAlert(sheetError)
            }
        }
        .sheet(isPresented: $showGift) {
            if let detail {
                GiftSheet { date, recipientName in
                    await sheetError.run {
                        _ = try await CellarAPI.gift(
                            wineId: detail.id,
                            giftedDate: GraphQLHelpers.formatISO8601(date),
                            recipientName: recipientName
                        )
                    } onSuccess: {
                        WineDetailCache.shared.remove(id: detail.id)
                        showGift = false
                        dismiss()
                        onRemoved?()
                    }
                }
                .presentationDetents([.height(250)])
                .errorAlert(sheetError)
            }
        }
        .sheet(isPresented: $showPlacement) {
            if let detail {
                NavigationStack {
                    CellarPlacementView(
                        wineId: detail.id,
                        wineName: detail.name,
                        beverageType: detail.beverageType,
                        wineColor: detail.color,
                        wineVintage: detail.vintage,
                        onCancel: { showPlacement = false }
                    ) { _ in
                        WineDetailCache.shared.remove(id: detail.id)
                        showPlacement = false
                        dismiss()
                        onRemoved?()
                    }
                }
            }
        }
        .sheet(isPresented: $showMove) {
            if let detail, let cellar = detail.cellar {
                BottleMoveView(
                    wineId: detail.id,
                    wineName: detail.name,
                    wineBeverageType: detail.beverageType,
                    wineColor: detail.color,
                    wineVintage: detail.vintage,
                    currentRow: cellar.row,
                    currentCol: cellar.col,
                    currentCellarId: cellar.cellarId,
                    onCancel: { showMove = false }
                ) { _, _ in
                    showMove = false
                    // The bottle may have changed cellar as well as slot: the
                    // sheet reads it back rather than guess.
                    Task { await loadData(showScrim: true) }
                    onUpdated?()
                }
            }
        }
        .sheet(item: $peopleTarget) { target in
            if let detail {
                WinePeopleSheet(target: target, contacts: mappedContent?.people(for: target) ?? []) { contacts in
                    await sheetError.run {
                        let saved: UserWineDetail
                        switch target {
                        case .giver:
                            guard let giver = contacts.first else { return }
                            if giver.name == detail.acquisition?.giver {
                                saved = detail
                            } else {
                                saved = try await WineAPI.saveSheet(id: detail.id, wine: UpdateWineRequest(giftedBy: giver.name))
                            }
                            var photos = peoplePhotos
                            photos.giver = giver
                            await savePeople(photos, for: saved)
                        case .company:
                            // A photo change alone never needs a network request.
                            if contacts.names == detail.consumption?.contacts ?? [] {
                                saved = detail
                            } else {
                                saved = try await WineAPI.saveNotes(id: detail.id, tasting: TastingEntry(contacts: contacts.names))
                            }
                            await savePhotos(contacts)
                        }
                        applyDetail(saved)
                    } onSuccess: {
                        peopleTarget = nil
                        onUpdated?()
                    }
                }
                .errorAlert(sheetError)
            }
        }
        .sheet(isPresented: $showRecommendation) {
            if let detail {
                RecommendationSheet(initial: detail.recommendation, contact: mappedContent?.recommendation?.person) { person, comment in
                    await sheetError.run {
                        let saved = try await WineAPI.saveNotes(
                            id: detail.id,
                            recommendation: RecommendationEntry(
                                recommenderName: person?.name,
                                comment: comment
                            )
                        )
                        var photos = peoplePhotos
                        photos.recommender = person
                        await savePeople(photos, for: saved)
                        applyDetail(saved)
                    } onSuccess: {
                        showRecommendation = false
                        onUpdated?()
                    }
                }
                .errorAlert(sheetError)
            }
        }
        .sheet(isPresented: $showLocationEditor) {
            if let detail {
                locationEditor(for: detail) { showLocationEditor = false }
            }
        }
        .sheet(isPresented: $showLocationMap) {
            if let detail, let latitude = detail.latitude, let longitude = detail.longitude {
                LocationMapSheet(
                    latitude: latitude,
                    longitude: longitude,
                    placeName: detail.placeName,
                    canAdjust: detail.isMine,
                    onAdjust: { adjustFromMap = true }
                )
                // The editor opens over the map, which then shows the new place.
                .sheet(isPresented: $adjustFromMap) {
                    if let detail = self.detail {
                        locationEditor(for: detail) { adjustFromMap = false }
                    }
                }
            }
        }
    }

    private func savePeople(_ photos: WineContactPhotos, for saved: UserWineDetail) async {
        let matching = photos.matching(giver: saved.acquisition?.giver, recommender: saved.recommendation?.recommenderName)
        guard matching != peoplePhotos else { return }
        peoplePhotos = matching
        await photoCache.savePeople(matching, for: saved.id)
    }

    private func savePhotos(_ contacts: [TastingCompanion]) async {
        let photos = contacts.thumbnails
        guard photos != companionPhotos else { return }
        companionPhotos = photos
        await photoCache.save(photos, for: wineId)
    }

    /// Rebuilds the cached page content whenever detail, cellars or upload state changes.
    private func rebuildContent() {
        if let detail {
            mappedContent = Self.mapContent(
                detail,
                cellars: cellars,
                isUploadingAttachment: isUploadingAttachment,
                photos: companionPhotos,
                peoplePhotos: peoplePhotos
            )
            mappedContent?.addedAttachmentID = addedAttachmentID
        } else if let preview {
            var content = Self.previewContent(preview, cellars: cellars)
            if !isLoading, !preview.showsPreliminaryDetails {
                content.phase = .failed
            }
            mappedContent = content
        } else {
            mappedContent = nil
        }
    }

    private func applyDetail(_ updated: UserWineDetail) {
        detailRevision += 1
        detail = updated
        WineDetailCache.shared.updateDetail(updated)
        rebuildContent()
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var readToolbar: some ToolbarContent {
        if let detail {
            let canOfferFromCellar = detail.cellar != nil && detail.cellar?.dateOut == nil
            if detail.isMine, detail.cellar == nil, detail.recommendation != nil {
                ToolbarItem {
                    ToolbarIconButton(title: "Ajouter à la cave", systemImage: "plus") {
                        showPlacement = true
                    }
                    .disabled(isSavingInPlace)
                }
            }

            ToolbarItemGroup {
                WineFavoriteButton(
                    isFavorite: pendingFavorite ?? (detail.consumption?.favorite == true),
                    action: toggleFavorite
                )

                Menu {
                    if detail.isMine {
                        Button("Modifier", systemImage: "pencil") {
                            isEditing = true
                        }
                    }

                    Section {
                        if detail.isMine {
                            Button {
                                showRecommendation = true
                            } label: {
                                Label("Conseillé par un ami", systemImage: "person.badge.plus")
                            }
                            .accessibilityIdentifier("menu-recommendation-button")
                        }

                        if canOfferFromCellar {
                            Button {
                                showGift = true
                            } label: {
                                Label("Offrir", systemImage: "gift")
                            }
                            .accessibilityIdentifier("menu-gift-button")
                        }
                    }

                    if detail.isMine {
                        Button("Supprimer", systemImage: "trash", role: .destructive) {
                            showDeleteConfirmation = true
                        }
                        .accessibilityIdentifier("delete-wine-button")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .disabled(isSavingInPlace)
                .accessibilityIdentifier("wine-detail-menu")
                .confirmationDialog(
                    "Supprimer ce vin ?",
                    isPresented: $showDeleteConfirmation,
                    titleVisibility: .visible,
                    presenting: detail
                ) { detail in
                    Button("Supprimer", role: .destructive) {
                        Task {
                            await actionError.run {
                                try await WineAPI.delete(id: detail.id)
                                await photoCache.save([:], for: detail.id)
                                await photoCache.savePeople(.init(), for: detail.id)
                            } onSuccess: {
                                WineDetailCache.shared.remove(id: detail.id)
                                dismiss()
                                onRemoved?()
                            }
                        }
                    }
                    .accessibilityIdentifier("choice-delete")
                } message: { _ in
                    Text("Cette action est irréversible. Le vin sera supprimé de votre collection, de la cave et de toutes les données associées.")
                }
            }
        }
    }

    private func locationEditor(for detail: UserWineDetail, onSaved: @escaping () -> Void) -> some View {
        LocationEditorSheet(initial: Self.locationDraft(from: detail)) { draft in
            // "Aucun lieu" has to say so out loud: an absent coordinate
            // reads as "unchanged" and would leave the old pin in place.
            let request = UpdateWineRequest(
                latitude: draft?.latitude,
                longitude: draft?.longitude,
                placeName: draft?.placeName,
                cleared: draft == nil ? [.latitude, .longitude, .placeName] : []
            )
            await sheetError.run {
                let saved = try await WineAPI.saveSheet(id: detail.id, wine: request)
                applyDetail(saved)
            } onSuccess: {
                onSaved()
                onUpdated?()
            }
        }
        .errorAlert(sheetError)
    }

    // MARK: - Actions

    /// What the page asks for. Taking the bottle out, moving it, editing it and its
    /// place open their sheets; the stars are saved at once.
    private func handle(_ action: WineDetailPage.Action) {
        guard !isSavingInPlace else { return }
        switch action {
        case .removeFromCellar: showRemovalChoice = true
        case .rate(let stars): rate(stars)
        case .move: showMove = true
        case .edit: isEditing = true
        case .showLocation: showLocationMap = detail != nil
        case .editLocation: showLocationEditor = detail?.isMine == true
        case .editRecommendation: showRecommendation = detail?.isMine == true
        case .addPeople(let target): peopleTarget = target
        case .addAttachment: showAttachmentChoice = true
        case .openAttachment(let attachment): Task { await openAttachment(attachment) }
        case .deleteAttachment(let attachment): Task { await deleteAttachment(attachment) }
        }
    }

    /// The viewer's one comment on the bottle, whoever owns it: a text replaces
    /// it, nil erases it.
    private func saveComment(_ text: String?) async -> Bool {
        guard let beverageId = detail?.id, !isSavingInPlace, !actionError.isRunning, !isRefreshing else {
            return false
        }
        var succeeded = false
        await actionError.run {
            applyDetail(try await WineAPI.setComment(beverageId: beverageId, text: text))
        } onSuccess: {
            succeeded = true
            onUpdated?()
        }
        return succeeded
    }

    /// The stars tapped on the hero, saved at once on the wine's note: the server
    /// merges them in, so the favourite and the tasting notes stay as they were.
    /// Zero stars erases the score.
    /// The stars fill at once; a failed save puts the previous rating back.
    private func rate(_ stars: Int) {
        guard let detail, (detail.consumption?.rating ?? 0) != stars,
              !isSavingInPlace, !actionError.isRunning, !isRefreshing else { return }
        pendingRating = stars
        Task {
            defer { pendingRating = nil }
            await actionError.run {
                let saved = try await WineAPI.saveNotes(id: detail.id, tasting: TastingEntry(rating: stars))
                applyDetail(saved)
            } onSuccess: {
                onUpdated?()
            }
        }
    }

    /// Send only the heart, so a favourite never changes the tasting or its date.
    private func toggleFavorite() {
        guard let detail, !isSavingInPlace, !actionError.isRunning, !isRefreshing else { return }
        let favorite = detail.consumption?.favorite != true
        pendingFavorite = favorite
        Task {
            defer { pendingFavorite = nil }
            await actionError.run {
                let saved = try await WineAPI.saveNotes(id: detail.id, tasting: TastingEntry(favorite: favorite))
                applyDetail(saved)
            } onSuccess: {
                onUpdated?()
            }
        }
    }

    // MARK: - Helpers

    private func loadData(showScrim: Bool) async {
        // An explicit pull-to-refresh shows the scrim; a background revalidation
        // over a cached detail stays completely silent.
        if showScrim, detail != nil { isRefreshing = true }
        defer { isRefreshing = false }
        let hadDetail = detail != nil
        let revision = detailRevision
        do {
            // Joins any in-flight prefetch kicked off when the user tapped the row,
            // overlapping the network call with the NavigationStack push animation.
            let loaded = try await WineDetailCache.shared.fetch(id: wineId, forceRefresh: showScrim)
            // A background read started on a cached sheet must not undo a saved edit.
            guard revision == detailRevision else { return }
            let updatedContent = Self.mapContent(
                loaded.detail,
                cellars: loaded.cellars,
                isUploadingAttachment: isUploadingAttachment,
                photos: companionPhotos,
                peoplePhotos: peoplePhotos
            )
            let alreadyShowingDetails = hadDetail || preview?.showsPreliminaryDetails == true
            withAnimation(alreadyShowingDetails ? nil : .easeOut(duration: 0.18)) {
                cellars = loaded.cellars
                detail = loaded.detail
                mappedContent = updatedContent
                error = nil
                isLoading = false
            }
        } catch {
            // Over content already on screen, keep showing it (stack rule 10-ios).
            if hadDetail || preview?.showsPreliminaryDetails == true {
                _ = reportError(error)
                isLoading = false
            } else {
                self.error = reportError(error)
                withAnimation(.easeOut(duration: 0.18)) {
                    isLoading = false
                    rebuildContent()
                }
            }
        }
    }

    /// One screen, one save: the sheet goes up as a single mutation, so the four
    /// records it spans land together or not at all. Only what the user touched is
    /// sent — an untouched wine must not grow an empty tasting note because its
    /// name was corrected.
    private func save(
        _ submission: WineEditSubmission,
        of detail: UserWineDetail
    ) async throws -> UserWineDetail {
        let initial = Self.editFields(from: detail, photos: companionPhotos)
        return try await WineAPI.saveSheet(
            id: detail.id,
            wine: submission.wine,
            tasting: submission.tasting == initial.tasting ? nil : submission.tasting,
            gift: submission.gift == initial.gift ? nil : submission.gift,
            recommendation: submission.recommendation == initial.recommendation
                ? nil
                : submission.recommendation
        )
    }

    private static func locationDraft(from detail: UserWineDetail) -> TastingLocationDraft? {
        guard let latitude = detail.latitude, let longitude = detail.longitude else { return nil }
        return TastingLocationDraft(
            latitude: latitude,
            longitude: longitude,
            placeName: detail.placeName
        )
    }

    // MARK: - Attachments

    /// A photo is recompressed before it leaves: a 12-megapixel capture is four
    /// megabytes of detail nobody will look at on a wine sheet, and every one of
    /// them is billed for as long as the bottle exists.
    private func upload(_ image: UIImage) async {
        guard let data = image.resized(maxDimension: 2048).jpegData(compressionQuality: 0.8) else {
            error = String(localized: "Photo illisible")
            return
        }
        await upload(data: data, fileName: "photo-\(Int(Date().timeIntervalSince1970)).jpg", contentType: "image/jpeg")
    }

    private func upload(fileAt url: URL) async {
        // A file handed over by the Files app lives outside our sandbox and is
        // only readable while the scope is open.
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            error = String(localized: "Fichier illisible")
            return
        }
        let contentType = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType
            ?? "application/octet-stream"
        await upload(data: data, fileName: url.lastPathComponent, contentType: contentType)
    }

    private func upload(data: Data, fileName: String, contentType: String) async {
        isUploadingAttachment = true
        rebuildContent()
        defer {
            isUploadingAttachment = false
            rebuildContent()
        }
        await attachmentError.run {
            let attachment = try await AttachmentAPI.upload(
                beverageId: wineId,
                data: data,
                fileName: fileName,
                contentType: contentType
            )
            self.detail?.attachments.append(attachment)
            addedAttachmentID = attachment.id
            if let updated = self.detail { WineDetailCache.shared.updateDetail(updated) }
            rebuildContent()
        } onSuccess: {
            onUpdated?()
        }
    }

    private func deleteAttachment(_ attachment: BeverageAttachment) async {
        await actionError.run {
            try await AttachmentAPI.delete(attachmentId: attachment.id)
            self.detail?.attachments.removeAll { $0.id == attachment.id }
            if let updated = self.detail { WineDetailCache.shared.updateDetail(updated) }
            rebuildContent()
        } onSuccess: {
            onUpdated?()
        }
    }

    /// The file is pulled down before it is shown: QuickLook renders photos and
    /// PDFs alike, but only from a local file.
    private func openAttachment(_ attachment: BeverageAttachment) async {
        await actionError.run {
            let url = try await AttachmentAPI.download(attachment)
            await MainActor.run { previewedFile = PreviewedFile(id: attachment.id, url: url) }
        }
    }

    /// Internal so the debug gallery can draw a sheet from a wine fixture.
    static func mapContent(
        _ detail: UserWineDetail,
        cellars: [CellarSummary],
        isUploadingAttachment: Bool,
        photos: [String: Data] = [:],
        peoplePhotos: WineContactPhotos = .init(),
        now: Date = .now
    ) -> WineDetailPage.Content {
        let day: (Date) -> String = { $0.formatted(date: .abbreviated, time: .omitted) }
        let inCellar = detail.cellar.map { $0.dateOut == nil } ?? false

        var facts: [WineFactList.Fact] = []
        func fact(_ title: String, _ value: String?, size: WineFactList.Size = .half, startsRow: Bool = false, _ id: String) {
            guard let value, !value.isEmpty else { return }
            facts.append(.init(title: title, value: value, size: size, startsRow: startsRow, id: id))
        }
        // Key figures share the top band (up to 3), identity & origin pair up cleanly,
        // grapes span full width, and cellar/ownership facts close on their own rows.
        // Written in the reader's decimal style, "13,5 %" in French, and "13 %" for a round degree.
        fact(String(localized: "Millésime"), detail.vintage.map(String.init), size: .compact, "vintage")
        fact(String(localized: "Alcool"), detail.alcoholContent.map {
            "\($0.formatted(.number.precision(.fractionLength(0...1)))) %"
        }, size: .compact, "alcohol")
        fact(String(localized: "Prix"), detail.purchasePrice.map { Money.formattedFromEur($0, fractionLength: 0) }, size: .compact, "price")
        fact(detail.beverageType.producerLabel, detail.domain, "producer")
        fact(String(localized: "Cuvée"), detail.cuvee, "cuvee")
        fact(String(localized: "Appellation"), detail.appellation, "appellation")
        fact(String(localized: "Classification"), detail.classification, "classification")
        fact(String(localized: "Région"), detail.region, "region")
        fact(String(localized: "Pays"), detail.country, "country")
        fact(String(localized: "Cépages"), detail.grapeVarieties.isEmpty ? nil : detail.grapeVarieties.joined(separator: ", "), size: .wide, "grapes")
        // A gift's inferred receipt day belongs only in history. Keep a purchase
        // date in the facts if one was actually entered.
        let acquisition = detail.acquisition
        let portraits = peoplePhotos.matching(giver: acquisition?.giver, recommender: detail.recommendation?.recommenderName)
        let purchased = acquisition?.giver == nil ? acquisition?.date : detail.recordedPurchaseDate
        var startsCellarRow = true
        func cellarFact(_ title: String, _ value: String?, _ id: String) {
            guard let value, !value.isEmpty else { return }
            facts.append(.init(title: title, value: value, startsRow: startsCellarRow, id: id))
            startsCellarRow = false
        }
        cellarFact(String(localized: "Propriétaire"), detail.ownerName, "owner")
        cellarFact(String(localized: "Date d'achat"), purchased.map(day), "purchaseDate")
        cellarFact(String(localized: "Entrée le"), detail.cellar.map { day($0.dateIn) }, "dateIn")

        return WineDetailPage.Content(
            hero: hero(
                of: WineSheetPreview(
                    id: detail.id,
                    name: detail.name,
                    beverageType: detail.beverageType,
                    subtype: detail.subtype,
                    color: detail.color,
                    producer: detail.domain,
                    vintage: detail.vintage,
                    appellation: detail.appellation,
                    region: detail.region,
                    country: detail.country,
                    classification: detail.classification,
                    labelFamily: detail.labelFamily,
                    labelTraits: detail.labelTraits,
                    isInCellar: inCellar,
                    rating: detail.consumption?.rating,
                    isFavorite: detail.consumption?.favorite == true
                )
            ),
            slot: inCellar ? detail.cellar.map { cellar in
                .init(
                    status: Self.timeInCellar(since: cellar.dateIn, now: now),
                    stocks: Self.stocks(of: detail, in: cellar, cellars: cellars)
                )
            } : nil,
            facts: facts,
            consumption: detail.consumption.map { consumption in
                .init(
                    date: consumption.consumedDate,
                    contacts: (consumption.contacts ?? []).map { .init(name: $0, thumbnail: photos[$0]) }
                )
            },
            timeline: timeline(detail, now: now),
            recommendation: detail.recommendation.map {
                .init(
                    recommenderName: $0.recommenderName.flatMap { $0.isEmpty ? nil : $0 },
                    thumbnail: portraits.recommender?.thumbnail,
                    comment: $0.comment.flatMap { $0.isEmpty ? nil : $0 }
                )
            },
            placeName: detail.placeName,
            latitude: detail.latitude,
            longitude: detail.longitude,
            opinions: detail.opinions,
            ownerName: detail.ownerName,
            attachments: detail.attachments,
            canEdit: detail.isMine,
            giver: acquisition?.giver.map { .init(name: $0, thumbnail: portraits.giver?.thumbnail) },
            canAttach: detail.isMine,
            isUploadingAttachment: isUploadingAttachment
        )
    }

    /// Every cellar holding a bottle of the wine, the bottle's own first, then in the
    /// household's order. Before the server lists the wine's bottles (an older
    /// cached sheet), the bottle alone.
    static func stocks(of detail: UserWineDetail, in cellar: CellarInfo, cellars: [CellarSummary]) -> [CellarStock] {
        let household = cellars.map { ($0.id, $0.name) }
        let own = cellar.cellarId ?? cellars.first?.id ?? ""
        var slots = detail.cuveeSlots
        if slots.isEmpty, let row = cellar.rowIndex, let col = cellar.colIndex {
            slots = [CuveeSlot(beverageId: detail.id, cellarId: own, row: row, col: col, rowLabel: cellar.row, colLabel: cellar.col)]
        }
        func summary(_ id: String) -> CellarSummary? {
            cellars.first { $0.id == id } ?? (cellars.count == 1 ? cellars.first : nil)
        }
        func name(_ id: String) -> String {
            summary(id)?.name.flatMap { $0.isEmpty ? nil : $0 }
                ?? CellarPositionLabel.cellarName(cellarId: id, cellars: household)
                ?? String(localized: "Cave")
        }
        guard !slots.isEmpty else {
            return [CellarStock(id: own, name: name(own), count: 1, plan: .pin, positions: ["\(cellar.row)\(cellar.col)"])]
        }
        let order = [own] + cellars.map(\.id).filter { $0 != own }
        let byCellar = Dictionary(grouping: slots, by: \.cellarId)
        let ids = order.filter { byCellar[$0] != nil } + byCellar.keys.filter { !order.contains($0) }.sorted()
        return ids.map { id in
            CellarStock(
                id: id, name: name(id),
                rows: summary(id)?.rows ?? 0, cols: summary(id)?.cols ?? 0,
                slots: (byCellar[id] ?? []).map { .init(row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel) }
            )
        }
    }

    /// The sheet before the wine has answered: drawn immediately from what the
    /// tapped row already knew (facts, slot, location, notes) so the user never
    /// stares at a spinner while the prefetched detail lands. Bare previews keep
    /// the hero-and-spinner opening phase. Internal so the debug gallery can draw it.
    static func previewContent(
        _ preview: WineSheetPreview,
        cellars: [CellarSummary] = [],
        now: Date = .now
    ) -> WineDetailPage.Content {
        guard preview.showsPreliminaryDetails else {
            var content = WineDetailPage.Content(hero: hero(of: preview), facts: [])
            content.phase = .loading
            return content
        }
        let day: (Date) -> String = { $0.formatted(date: .abbreviated, time: .omitted) }
        var facts: [WineFactList.Fact] = []
        func fact(_ title: String, _ value: String?, size: WineFactList.Size = .half, startsRow: Bool = false, _ id: String) {
            guard let value, !value.isEmpty else { return }
            facts.append(.init(title: title, value: value, size: size, startsRow: startsRow, id: id))
        }
        fact(String(localized: "Millésime"), preview.vintage.map(String.init), size: .compact, "vintage")
        fact(String(localized: "Alcool"), preview.alcoholContent.map {
            "\($0.formatted(.number.precision(.fractionLength(0...1)))) %"
        }, size: .compact, "alcohol")
        fact(String(localized: "Prix"), preview.purchasePrice.map { Money.formattedFromEur($0, fractionLength: 0) }, size: .compact, "price")
        fact(preview.beverageType.producerLabel, preview.producer, "producer")
        fact(String(localized: "Appellation"), preview.appellation, "appellation")
        fact(String(localized: "Classification"), preview.classification, "classification")
        fact(String(localized: "Région"), preview.region, "region")
        fact(String(localized: "Pays"), preview.country, "country")
        fact(String(localized: "Cépages"), preview.grapeVarieties.isEmpty ? nil : preview.grapeVarieties.joined(separator: ", "), size: .wide, "grapes")
        var startsCellarRow = true
        func cellarFact(_ title: String, _ value: String?, _ id: String) {
            guard let value, !value.isEmpty else { return }
            facts.append(.init(title: title, value: value, startsRow: startsCellarRow, id: id))
            startsCellarRow = false
        }
        cellarFact(String(localized: "Propriétaire"), preview.ownerName, "owner")
        if preview.giftedBy == nil, let rawDate = preview.purchaseDate,
           let parsed = GraphQLHelpers.parseISO8601(rawDate) ?? GraphQLHelpers.parseISODate(rawDate) {
            cellarFact(String(localized: "Date d'achat"), day(parsed), "purchaseDate")
        }
        cellarFact(String(localized: "Entrée le"), preview.slotDateIn.map(day), "dateIn")

        var slot: WineDetailPage.Content.Slot?
        if preview.isInCellar, let position = preview.slotPosition {
            let household = cellars.map { ($0.id, $0.name) }
            let summary = cellars.first { $0.id == preview.slotCellarId } ?? (cellars.count == 1 ? cellars.first : nil)
            let rows = preview.slotCellarRows ?? summary?.rows ?? 0
            let cols = preview.slotCellarCols ?? summary?.cols ?? 0
            let cellarName = preview.slotCellarName
                ?? summary?.name.flatMap { $0.isEmpty ? nil : $0 }
                ?? CellarPositionLabel.cellarName(cellarId: preview.slotCellarId, cellars: household)
                ?? String(localized: "Cave")
            let rowLabel = String(position.prefix(while: \.isLetter))
            var slots: [CellarStock.Slot] = []
            if let r = preview.slotRowIndex, let c = preview.slotColIndex,
               let colLabel = Int(position.dropFirst(rowLabel.count)) {
                slots = [.init(row: r, col: c, rowLabel: rowLabel, colLabel: colLabel)]
            }
            slot = .init(
                status: preview.slotDateIn.map { Self.timeInCellar(since: $0, now: now) },
                stocks: slots.isEmpty
                    ? [CellarStock(id: preview.slotCellarId ?? "", name: cellarName, count: 1, plan: .pin, positions: [position])]
                    : [CellarStock(id: preview.slotCellarId ?? "", name: cellarName, rows: rows, cols: cols, slots: slots)]
            )
        }

        let consumption: WineDetailPage.Content.Consumption? = if preview.consumedDate != nil || !preview.contacts.isEmpty {
            .init(
                date: preview.consumedDate,
                contacts: preview.contacts.map { .init(name: $0, thumbnail: nil) }
            )
        } else {
            nil
        }

        let recommendation: WineDetailPage.Content.Recommendation? = if preview.recommendedBy != nil || preview.recommendationComment != nil {
            .init(
                recommenderName: preview.recommendedBy.flatMap { $0.isEmpty ? nil : $0 },
                thumbnail: nil,
                comment: preview.recommendationComment.flatMap { $0.isEmpty ? nil : $0 }
            )
        } else {
            nil
        }

        return WineDetailPage.Content(
            hero: hero(of: preview),
            phase: .hydrating,
            slot: slot,
            facts: facts,
            consumption: consumption,
            timeline: [],
            recommendation: recommendation,
            placeName: preview.placeName,
            latitude: preview.latitude,
            longitude: preview.longitude,
            ownerName: preview.ownerName,
            attachments: [],
            canEdit: preview.isMine,
            giver: preview.giftedBy.flatMap { $0.isEmpty ? nil : .init(name: $0, thumbnail: nil) },
            canAttach: preview.isMine,
            isUploadingAttachment: false
        )
    }

    /// The hero, from the loaded wine or from the row it was tapped on: one path, so
    /// the bottle and its words do not move when the wine answers.
    private static func hero(of wine: WineSheetPreview) -> WineDetailPage.Content.Hero {
        let kind = wine.beverageType == .wine
            ? wine.subtype?.label(for: .wine) ?? wine.color?.label
            : wine.beverageType.kindLabel(wine.subtype)
        // "Margaux, Bordeaux": the appellation, then the region when it says more.
        let places = [wine.appellation, wine.region ?? wine.country].compactMap { $0 }
        let place = places.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            .joined(separator: ", ")
        let origin = [kind, place.isEmpty ? nil : place].compactMap { $0 }.joined(separator: " · ")
        let domain = ProducerOverline.domain(for: wine.producer, name: wine.name)
        let subtitle = [domain, wine.vintage.map(String.init)].compactMap { $0 }.joined(separator: " · ")
        return .init(
            bottle: .init(
                style: .of(
                    id: wine.id,
                    beverageType: wine.beverageType,
                    subtype: wine.subtype,
                    color: wine.color,
                    family: wine.labelFamily,
                    traits: wine.labelTraits,
                    vintage: wine.vintage
                ),
                // Written as the home writes it, so the bottle is the same one.
                text: .init(
                    producer: ProducerOverline.text(for: wine.producer, name: wine.name),
                    name: wine.name,
                    vintage: wine.vintage,
                    appellation: wine.appellation,
                    classification: wine.classification,
                    kind: wine.beverageType == .wine ? nil : kind
                )
            ),
            tint: WineTint(beverageType: wine.beverageType, subtype: wine.subtype, color: wine.color),
            scene: .of(
                beverageType: wine.beverageType, subtype: wine.subtype, color: wine.color,
                appellation: wine.appellation, region: wine.region, name: wine.name, family: wine.labelFamily
            ),
            // The same question the home asks, so the wine stands in the same place.
            photo: wine.knowsOrigin || wine.beverageType != .wine
                ? VineyardAtlas.photo(
                    beverageType: wine.beverageType, subtype: wine.subtype, country: wine.country,
                    appellation: wine.appellation, region: wine.region
                )
                : nil,
            awaitsOrigin: wine.beverageType == .wine && !wine.knowsOrigin,
            name: wine.name,
            subtitle: subtitle.isEmpty ? nil : subtitle,
            origin: origin.isEmpty ? nil : origin,
            isInCellar: wine.isInCellar,
            rating: wine.rating,
            isFavorite: wine.isFavorite
        )
    }

    /// "En cave depuis 41 jours", then in months past two months and in years past two
    /// years, as a person would say it.
    static func timeInCellar(since dateIn: Date, now: Date) -> String {
        let parts = Calendar.current.dateComponents([.day, .month, .year], from: dateIn, to: now)
        let days = max(Calendar.current.dateComponents([.day], from: dateIn, to: now).day ?? 0, 0)
        if let years = parts.year, years >= 2 {
            return String(localized: "En cave depuis \(years) ans")
        }
        let months = (parts.year ?? 0) * 12 + (parts.month ?? 0)
        if months >= 2 {
            return String(localized: "En cave depuis \(months) mois")
        }
        return String(localized: "En cave depuis \(days) jours")
    }

    private static func editFields(from detail: UserWineDetail, photos: [String: Data]) -> WineEditForm.Fields {
        return WineEditForm.Fields(
            name: detail.name,
            beverageType: detail.beverageType,
            color: detail.color ?? .red,
            subtype: detail.subtype,
            domain: detail.domain ?? "",
            cuvee: detail.cuvee ?? "",
            vintage: detail.vintage.map(String.init) ?? "",
            appellation: detail.appellation ?? "",
            region: detail.region ?? "",
            country: detail.country ?? "",
            classification: detail.classification ?? "",
            grapeVarieties: detail.grapeVarieties.joined(separator: ", "),
            purchasePrice: detail.purchasePrice.map(Money.editableTextFromEur) ?? "",
            purchaseDate: detail.recordedPurchaseDate,
            suggestedPurchaseDate: detail.createdAt,
            drinkFrom: detail.drinkFrom.map(String.init) ?? "",
            drinkUntil: detail.drinkUntil.map(String.init) ?? "",
            giftedBy: detail.giftedBy ?? "",
            notes: detail.notes ?? "",
            alcoholContent: detail.alcoholContent.map(Money.decimalText) ?? "",
            place: Self.locationDraft(from: detail),
            gift: detail.gift.map {
                GiftDraft(recipientName: $0.recipientName ?? "", date: $0.giftedDate)
            },
            tasting: TastingDraft(
                rating: detail.consumption?.rating ?? 0,
                consumedDate: detail.consumption?.consumedDate,
                contacts: (detail.consumption?.contacts ?? []).map { .init(name: $0, thumbnail: photos[$0]) },
                tastingNotes: detail.consumption?.tastingNotes ?? ""
            ),
            recommendation: RecommendationDraft(
                recommenderName: detail.recommendation?.recommenderName ?? "",
                comment: detail.recommendation?.comment ?? ""
            )
        )
    }
}

#Preview("Bottle taken out") {
    NavigationStack { WineDetailView(wineId: "5d288fc9-864d-4633-862a-b4410cf8b64a") }
}

#Preview("In cellar") {
    NavigationStack { WineDetailView(wineId: "c2f5486a-29d6-4a32-b3e9-323ab1bee3d1") }
}

#Preview("Recommend") {
    NavigationStack { WineDetailView(wineId: "19fe3138-e125-4df9-afe6-90e1505a0326") }
}


/// The local copy being shown in the document viewer.
private struct PreviewedFile: Identifiable {
    let id: String
    let url: URL
}

private extension View {
    /// The ways a file gets in, kept together so the sheet itself stays about
    /// the wine. A source picked on the sheet is acted on once it is closed:
    /// the camera, the system picker and the Files browser are presentations of
    /// their own and would fight the sheet on its way out.
    func attachmentPickers(
        showChoice: Binding<Bool>,
        pendingSource: Binding<AttachmentSource?>,
        showCamera: Binding<Bool>,
        showPhotoPicker: Binding<Bool>,
        pickedPhoto: Binding<PhotosPickerItem?>,
        showFileImporter: Binding<Bool>,
        onImage: @escaping (UIImage) -> Void,
        onFile: @escaping (URL) -> Void,
        onFailure: @escaping (String) -> Void
    ) -> some View {
        sheet(isPresented: showChoice) {
            switch pendingSource.wrappedValue {
            case .camera: showCamera.wrappedValue = true
            case .library: showPhotoPicker.wrappedValue = true
            case .files: showFileImporter.wrappedValue = true
            case nil: break
            }
            pendingSource.wrappedValue = nil
        } content: {
            AttachmentSourceSheet(
                onCamera: {
                    pendingSource.wrappedValue = .camera
                    showChoice.wrappedValue = false
                },
                onAllPhotos: {
                    pendingSource.wrappedValue = .library
                    showChoice.wrappedValue = false
                },
                onFiles: {
                    pendingSource.wrappedValue = .files
                    showChoice.wrappedValue = false
                },
                onPickedPhoto: onImage
            )
        }
        .fullScreenCover(isPresented: showCamera) {
            CameraPicker(
                onCapture: { image in
                    showCamera.wrappedValue = false
                    onImage(image)
                },
                onCancel: { showCamera.wrappedValue = false }
            )
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: showPhotoPicker, selection: pickedPhoto, matching: .images)
        .onChange(of: pickedPhoto.wrappedValue) { _, item in
            guard let item else { return }
            Task {
                defer { pickedPhoto.wrappedValue = nil }
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data)
                else {
                    onFailure(String(localized: "Photo illisible"))
                    return
                }
                onImage(image)
            }
        }
        .fileImporter(isPresented: showFileImporter, allowedContentTypes: [.pdf, .image]) { result in
            switch result {
            case .success(let url): onFile(url)
            case .failure(let error): onFailure(error.localizedDescription)
            }
        }
    }
}
