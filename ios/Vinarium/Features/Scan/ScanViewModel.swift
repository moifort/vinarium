import Foundation
import SwiftUI

enum ScanStep {
    case camera
    /// The photo read, absent when the beverage was named in words.
    case review(ScanResult, Data?)
    case placing(id: String, name: String, beverageType: BeverageType, color: WineColor?, vintage: Int?)
    /// The bottles of a wine case, placed one after another.
    case placingCase([BottleToPlace])
    case confirmed(name: String, beverageType: BeverageType, color: WineColor?, position: BottlePlace)
    case favoriteSaved
    case recommendationSaved
    case saved
}

/// The full state of the form at submit time, plus the destination picked in the
/// popup. The wine carries the scalar fields (`giftedBy` included); the tasting and
/// the recommendation are persisted separately, depending on what was filled in.
struct ScanSubmission {
    let request: CreateWineRequest
    let peoplePhotos: WineContactPhotos
    let choice: ScanDestination
    /// One, or those of a wine case.
    let bottles: Int
    /// How the placement draws each bottle, and the line under its name.
    let look: WineSheetPreview
    let details: String
    let favorite: Bool
    let rating: Int
    let tastingDate: Date
    let contacts: [TastingCompanion]
    let tastingNotes: String?
    let recommenderName: String?
    let recommendationComment: String?
}

@MainActor @Observable
final class ScanViewModel {
    var step: ScanStep = .camera
    var error: String?
    /// The AI analysis is running: the flow sheet shows the orb and the camera is off.
    /// True while the photo loads and until the AI answers.
    var isAnalyzing = false
    /// The AI recognized nothing on the photo: the flow sheet stays open and shows
    /// the "no label detected" message (an inner phase, not a second sheet), which
    /// avoids a close-then-reopen fade.
    var scanNotRecognized = false
    /// The monthly scan allowance is exhausted: the flow falls back to the camera
    /// and the paywall is presented on top, rather than an error alert.
    var paywallShown = false
    /// The paywall to present once the flow sheet is closed. Presenting a sheet
    /// while another one is dismissing fails, so it is deferred to `onDismiss`.
    private var pendingPaywall = false
    var isSaving = false
    var pendingLocation: TastingLocationDraft?
    /// Typed on the add-a-wine sheet before the camera opened: it goes with
    /// every photo taken in this scanner and settles what the label leaves out.
    var description: String?
    /// Web-enriched metadata arriving asynchronously while the review form is open.
    var enrichment: BeverageEnrichment?
    private var enrichmentTask: Task<Void, Never>?
    private var labelTask: Task<Data?, Never>?

    /// `original` is the shot before it was sized for the reading: the label kept
    /// on the drawn bottle is cut from it, and it never leaves the phone.
    func capturePhoto(_ imageData: Data, original: Data? = nil) {
        let description = description
        analyze(imageData: imageData, original: original, enrichAfterward: true, description: description) {
            try await WineAPI.scan(imageData: imageData, description: description, enrich: false)
        }
    }

    /// Names the beverage from the typed description alone, no photo.
    func identify(_ description: String) {
        analyze(imageData: nil, original: nil, enrichAfterward: false, description: description) {
            try await WineAPI.identify(description: description)
        }
    }

    private func analyze(
        imageData: Data?,
        original: Data?,
        enrichAfterward: Bool,
        description: String?,
        request: @escaping () async throws -> ScanResult
    ) {
        labelTask?.cancel()
        labelTask = nil
        enrichmentTask?.cancel()
        enrichmentTask = nil
        enrichment = nil
        isAnalyzing = true
        scanNotRecognized = false
        error = nil
        track(.scanStarted)

        Task {
            do {
                let result = try await request()
                if result.recognized {
                    track(.scanSucceeded)
                    // Inside the flow sheet, the analysis overlay fades out to reveal
                    // the review: the sheet stays open (step is no longer the camera).
                    self.step = .review(result, imageData)
                    if HybridLabelStore.enabled, let photo = original ?? imageData, let traits = result.hybridLabelTraits {
                        labelTask = Task {
                            await HybridLabelExtractor.extract(from: photo, traits: traits)
                        }
                    }
                    self.isAnalyzing = false
                    if enrichAfterward {
                        self.startEnrichment(for: result, description: description)
                    }
                } else {
                    // The sheet stays open and switches to the error message.
                    track(.scanNoResult)
                    self.scanNotRecognized = true
                    self.isAnalyzing = false
                }
            } catch let apiError as APIError where apiError.domainCode == "QUOTA_EXHAUSTED" {
                // This is not a failure, it is where the plan stops. The flow sheet
                // closes, then the paywall is presented from `onDismiss`.
                track(.scanBlockedByQuota)
                self.pendingPaywall = true
                self.isAnalyzing = false
            } catch {
                self.error = reportError(error)
                self.isAnalyzing = false
            }
        }
    }

    /// Fetches slower web-search metadata (price, drinking window, grape varieties)
    /// while the review form is already open. Skips the network call if the initial
    /// result already came complete from the scan cache or stub.
    private func startEnrichment(for result: ScanResult, description: String?) {
        let hasMarketFields = result.estimatedPrice != nil
            && (result.beverageType != .wine
                || (result.drinkFrom != nil && result.drinkUntil != nil && !result.grapeVarieties.isEmpty))
        guard !hasMarketFields else { return }
        enrichmentTask = Task {
            guard let enriched = try? await WineAPI.enrich(result, description: description),
                  !Task.isCancelled else { return }
            self.enrichment = enriched
        }
    }

    /// Leaves the "nothing found" phase: closes the flow sheet and goes back to the
    /// camera so another photo can be taken.
    func dismissNotRecognized() {
        scanNotRecognized = false
    }

    /// Presents the deferred paywall once the flow sheet is fully dismissed.
    func flushPendingOutcome() {
        guard pendingPaywall else { return }
        pendingPaywall = false
        paywallShown = true
    }

    /// True as soon as the camera step is left behind: the flow sheet (analysis,
    /// nothing found, review, placement, confirmation) is then presented over the camera.
    var isFlowActive: Bool {
        if isAnalyzing || scanNotRecognized { return true }
        if case .camera = step { return false }
        return true
    }

    /// The camera only streams on the camera step, outside of any flow: once a
    /// photo is taken the stream is closed, and it opens again on the way back.
    var isCameraLive: Bool {
        !isFlowActive && !paywallShown
    }

    func attachLocation(_ draft: TastingLocationDraft?) {
        pendingLocation = draft
    }

    func resolvePendingPlaceName() async {
        guard let location = pendingLocation, location.placeName == nil else { return }
        let name = await PlaceNameResolver.resolve(location.coordinate)
        if name != nil, var current = pendingLocation,
           current.latitude == location.latitude, current.longitude == location.longitude {
            current.placeName = name
            pendingLocation = current
        }
    }

    func submit(_ submission: ScanSubmission) async {
        guard !isSaving else { return }
        enrichmentTask?.cancel()
        enrichmentTask = nil
        isSaving = true
        error = nil
        defer { isSaving = false }
        do {
            // The bottle, its tasting note and its recommendation land in one
            // mutation: a failure leaves nothing behind, so a retry starts over.
            let formatter = ISO8601DateFormatter()
            let photos = CompanionPhotoCache()
            let labels = HybridLabelStore()
            let tasting = tastingEntry(submission, formatter: formatter)
            let recommendation = recommendationEntry(submission)
            let wines = submission.bottles > 1
                ? try await WineAPI.createCase(
                    submission.request, bottles: submission.bottles, tasting: tasting, recommendation: recommendation
                )
                : [try await WineAPI.create(submission.request, tasting: tasting, recommendation: recommendation)]
            // The tasting, the people and their photos go with the first bottle.
            guard let wine = wines.first else { throw APIError.invalidResponse }
            if let crop = await labelTask?.value {
                await labels.save([wine.id: crop])
            }
            labelTask = nil
            if submission.peoplePhotos != WineContactPhotos() {
                await photos.savePeople(submission.peoplePhotos, for: wine.id)
            }
            if !submission.contacts.isEmpty {
                await photos.save(submission.contacts.thumbnails, for: wine.id)
            }
            // The activation metric, counted where the bottle is really created.
            // Every bottle reaches the form through a scan today; the source is
            // carried anyway, for the day one does not.
            for _ in wines { track(.bottleAdded(source: .scan)) }

            switch submission.choice {
            case .cellar where wines.count > 1:
                step = .placingCase(wines.map { BottleToPlace($0, of: submission) })
            case .cellar:
                step = .placing(
                    id: wine.id,
                    name: wine.name,
                    beverageType: wine.beverageType,
                    color: wine.color,
                    vintage: wine.vintage
                )
            case .justSave:
                // The closing screen reflects what the form carried (favorite /
                // recommendation) rather than the popup choice: it points the list
                // at the right view.
                if submission.favorite {
                    step = .favoriteSaved
                } else if hasRecommendation(submission) {
                    step = .recommendationSaved
                } else {
                    step = .saved
                }
            }
        } catch {
            self.error = reportError(error)
        }
    }

    /// The tasting note the form carries, if any: an explicit favorite, a star
    /// rating, or notes/contacts.
    private func tastingEntry(_ s: ScanSubmission, formatter: ISO8601DateFormatter) -> TastingEntry? {
        let markFavorite = s.favorite
        let hasTastingDetails = s.rating > 0 || s.tastingNotes != nil || !s.contacts.isEmpty
        guard markFavorite || hasTastingDetails else { return nil }
        return TastingEntry(
            consumedDate: formatter.string(from: s.tastingDate),
            rating: s.rating == 0 ? nil : s.rating,
            contacts: s.contacts.isEmpty ? nil : s.contacts.names,
            tastingNotes: s.tastingNotes,
            favorite: markFavorite ? true : nil
        )
    }

    /// The recommendation the form carries, when a recommender name or a comment
    /// was filled in.
    private func recommendationEntry(_ s: ScanSubmission) -> RecommendationEntry? {
        let (name, comment) = recommendationFields(s)
        guard name != nil || comment != nil else { return nil }
        return RecommendationEntry(recommenderName: name, comment: comment)
    }

    /// Does the form carry a recommendation (a name or a comment)?
    private func hasRecommendation(_ s: ScanSubmission) -> Bool {
        let (name, comment) = recommendationFields(s)
        return name != nil || comment != nil
    }

    /// Single source for the normalized recommendation fields: the closing screen and
    /// the persistence step must see exactly the same thing.
    private func recommendationFields(_ s: ScanSubmission) -> (name: String?, comment: String?) {
        (
            s.recommenderName?.isEmpty == false ? s.recommenderName : nil,
            s.recommendationComment?.isEmpty == false ? s.recommendationComment : nil
        )
    }

    /// Back to the camera, flow state cleared. The pending outcome is not flow
    /// state and deliberately survives: SwiftUI writes `false` into the flow
    /// sheet's binding while it closes, which lands here *before* `onDismiss`, so
    /// clearing the paywall here would erase the very thing that closed the sheet.
    func reset() {
        labelTask?.cancel()
        labelTask = nil
        enrichmentTask?.cancel()
        enrichmentTask = nil
        enrichment = nil
        step = .camera
        error = nil
        isAnalyzing = false
        scanNotRecognized = false
        pendingLocation = nil
    }
}

extension ScanStep: Equatable {
    static func == (lhs: ScanStep, rhs: ScanStep) -> Bool {
        switch (lhs, rhs) {
        case (.camera, .camera), (.favoriteSaved, .favoriteSaved), (.recommendationSaved, .recommendationSaved), (.saved, .saved): return true
        case (.review, .review), (.placing, .placing), (.placingCase, .placingCase), (.confirmed, .confirmed): return true
        default: return false
        }
    }
}

extension BottleToPlace {
    /// One bottle of the case the reader just added.
    init(_ wine: Wine, of submission: ScanSubmission) {
        self.init(
            id: wine.id, line: 0,
            producer: ProducerOverline.text(for: submission.request.domain, name: wine.name),
            details: submission.details, look: submission.look, cases: 1
        )
    }
}
