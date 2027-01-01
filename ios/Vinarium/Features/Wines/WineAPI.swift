import Apollo
import Foundation

/// One page of the wine list, mirroring the server's `Wines` payload.
struct WinePage {
    let items: [Wine]
    let hasMore: Bool
}

enum WineAPI {
    /// The views the server answers whole, whatever the page asked.
    enum View: Sendable {
        case inCellar, tasted, favorites, gifts, wishes

        fileprivate var arguments: (mode: VinariumGraphQL.BeverageListMode, status: VinariumGraphQL.BeverageStatusFilter) {
            switch self {
            case .inCellar: (.all, .inCellar)
            case .tasted: (.all, .consumed)
            case .favorites: (.favorites, .all)
            case .gifts: (.gifted, .all)
            case .wishes: (.recommended, .all)
            }
        }
    }

    static func whole(_ view: View) async throws -> [Wine] {
        let (mode, status) = view.arguments
        return try await page(mode: mode, status: status, kind: nil, sort: .recent, limit: 15, after: nil).items
    }

    /// Every drink known, kept in a cellar or tasted elsewhere, each once: what the first
    /// page counts and what its cards open.
    static func known() async throws -> [Wine] {
        async let inCellar = whole(.inCellar)
        async let tasted = whole(.tasted)
        async let favorites = whole(.favorites)
        async let gifted = whole(.gifts)
        return try await WinesShowcase.known(inCellar: inCellar, tasted: tasted, favorites: favorites, gifted: gifted)
    }

    /// A page of every drink.
    static func list(kind: WinesShowcase.Kind?, sort: WineSort, limit: Int, after: String?) async throws -> WinePage {
        try await page(mode: .all, status: .all, kind: kind, sort: sort, limit: limit, after: after)
    }

    private static func page(
        mode: VinariumGraphQL.BeverageListMode, status: VinariumGraphQL.BeverageStatusFilter,
        kind: WinesShowcase.Kind?, sort: WineSort, limit: Int, after: String?
    ) async throws -> WinePage {
        let query = VinariumGraphQL.WineListQuery(
            mode: .some(.case(mode)),
            status: .some(.case(status)),
            color: .none,
            beverageType: .none,
            kind: kind.map { .some(.case($0.graphQLValue)) } ?? .none,
            sort: .some(.case(sort.graphQLValue)),
            order: .some(.case(sort.isDescending ? .desc : .asc)),
            // By date or by stars nothing is missing or the server already puts it last; left
            // out, the default list stays a page read straight from the database.
            unknownLast: sort == .recent || sort == .rating ? .none : .some(true),
            limit: .some(Int32(limit)),
            after: GraphQLHelpers.graphQLNullable(after)
        )
        let data = try await GraphQLHelpers.fetch(GraphQLClient.shared.apollo, query: query)
        return WinePage(
            items: data.beverages.items.map { Wine(listFields: $0.fragments.wineListFields) },
            hasMore: data.beverages.hasMore
        )
    }

    /// The sheet in one request: the wine, and the household's cellars that name its
    /// slot and draw its grid.
    static func getDetail(id: String) async throws -> (detail: UserWineDetail, cellars: [CellarSummary]) {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.WineDetailQuery(id: id)
        )
        guard let wine = data.beverage else { throw APIError.invalidResponse }
        let cellars = data.cellars.map {
            CellarSummary(id: $0.id, name: $0.name, isPrimary: $0.isPrimary, isOpen: $0.layout == .open, rows: $0.rows, cols: $0.cols)
        }
        return (mapDetail(wine.fragments.wineDetailFields), cellars)
    }

    /// The people already named on the account's own bottles.
    static func people() async throws -> [KnownPerson] {
        let data = try await GraphQLHelpers.fetch(GraphQLClient.shared.apollo, query: VinariumGraphQL.PeopleQuery())
        return data.people.map {
            KnownPerson(name: $0.name, gave: Int($0.gave), received: Int($0.received), recommended: Int($0.recommended), tasted: Int($0.tasted))
        }
    }

    /// Add a bottle together with what the form already says about it: the
    /// viewer's tasting note and the recommendation behind it land with the bottle,
    /// in one mutation, or none of them does.
    static func create(
        _ request: CreateWineRequest,
        tasting: TastingEntry? = nil,
        recommendation: RecommendationEntry? = nil
    ) async throws -> Wine {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.AddWineMutation(input: completeInput(request, tasting, recommendation))
        )
        return added(data.addBeverage.fragments.addedBeverageFields)
    }

    /// Adds a wine case, one bottle per bottle it holds, in one mutation. What was said of
    /// the wine lands with the first one.
    static func createCase(
        _ request: CreateWineRequest,
        bottles: Int,
        tasting: TastingEntry? = nil,
        recommendation: RecommendationEntry? = nil
    ) async throws -> [Wine] {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.AddCaseMutation(
                input: completeInput(request, tasting, recommendation), bottles: Int32(bottles)
            )
        )
        return data.addCase.map { added($0.fragments.addedBeverageFields) }
    }

    private static func completeInput(
        _ request: CreateWineRequest, _ tasting: TastingEntry?, _ recommendation: RecommendationEntry?
    ) -> VinariumGraphQL.AddBeverageInput {
        var input = addWineInput(from: request)
        input.tasting = tasting.map { .some($0.graphQLInput) } ?? .none
        input.recommendation = recommendation.map { .some($0.graphQLInput) } ?? .none
        return input
    }

    private static func added(_ created: VinariumGraphQL.AddedBeverageFields) -> Wine {
        let details = created.details?.asWineDetails
        return Wine(
            id: created.id,
            name: created.name,
            beverageType: BeverageType(graphql: created.beverageType),
            color: details?.color.map { WineColor(graphql: $0) },
            subtype: created.subtype.flatMap { BeverageSubtype(graphql: $0) },
            vintage: details?.vintage,
            createdAt: GraphQLHelpers.parseISO8601(created.createdAt) ?? Date(),
            updatedAt: GraphQLHelpers.parseISO8601(created.updatedAt) ?? Date()
        )
    }

    static func delete(id: String) async throws {
        _ = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.DeleteWineMutation(id: id)
        )
    }

    /// Reads a label photo. A description typed alongside is read with it and
    /// settles what the label does not show. Defaults to `enrich: false` so the
    /// review form opens immediately while `enrich(_:description:)` finishes in
    /// the background.
    static func scan(
        imageData: Data,
        description: String? = nil,
        enrich: Bool = false
    ) async throws -> ScanResult {
        let base64 = imageData.base64EncodedString()
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.ScanWineMutation(
                imageBase64: base64,
                description: description.map { .some($0) } ?? .none,
                enrich: .some(enrich)
            ),
            changesData: false
        )
        return ScanResult(data.scanBeverage.fragments.scanResultFields)
    }

    /// Enriches an already-identified beverage with web metadata (price,
    /// drinking window, grape varieties and missing origin fields).
    static func enrich(_ result: ScanResult, description: String? = nil) async throws -> BeverageEnrichment {
        let input = VinariumGraphQL.EnrichBeverageInput(
            alcoholContent: GraphQLHelpers.graphQLNullable(result.alcoholContent),
            appellation: GraphQLHelpers.graphQLNullable(result.appellation),
            beverageType: result.beverageType.graphQLValue,
            classification: GraphQLHelpers.graphQLNullable(result.classification),
            color: result.color.map { .some(graphQLColor($0)) } ?? .none,
            country: GraphQLHelpers.graphQLNullable(result.country),
            cuvee: GraphQLHelpers.graphQLNullable(result.cuvee),
            description: description.map { .some($0) } ?? .none,
            domain: GraphQLHelpers.graphQLNullable(result.domain),
            grapeVarieties: result.grapeVarieties.isEmpty ? .none : .some(result.grapeVarieties),
            name: result.name,
            region: GraphQLHelpers.graphQLNullable(result.region),
            subtype: result.subtype.map { .some($0.graphql) } ?? .none,
            vintage: result.vintage.map { .some(Int32($0)) } ?? .none
        )
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.EnrichBeverageQuery(input: input)
        )
        return BeverageEnrichment(data.enrichBeverage)
    }

    /// Names a beverage from what is typed about it, without a photo. Same
    /// answer, same allowance as a scan.
    static func identify(description: String) async throws -> ScanResult {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.IdentifyWineMutation(description: description),
            changesData: false
        )
        return ScanResult(data.identifyBeverage.fragments.scanResultFields)
    }

    /// Save the whole wine sheet in one call. The bottle, its tasting note, its
    /// gift and its recommendation are four records: sending them one mutation at a
    /// time meant four round trips and a half-saved sheet as soon as one failed.
    /// Only the parts the user touched are sent — an absent part is left alone.
    /// Returns the sheet as saved, so the screen needs no second read.
    static func saveSheet(
        id: String,
        wine: UpdateWineRequest,
        tasting: TastingDraft? = nil,
        gift: GiftDraft? = nil,
        recommendation: RecommendationDraft? = nil
    ) async throws -> UserWineDetail {
        return try await save(
            id: id,
            VinariumGraphQL.BeverageSheetInput(
                beverage: .some(updateWineInput(from: wine)),
                gift: gift.map { draft in
                    .some(
                        VinariumGraphQL.GivenGiftInput(
                            giftedDate: .some(GraphQLHelpers.formatISO8601(draft.date)),
                            recipientName: GraphQLHelpers.graphQLNullable(draft.recipientName)
                        )
                    )
                } ?? .none,
                recommendation: recommendation.map { draft in
                    .some(
                        RecommendationEntry(
                            recommenderName: draft.recommenderName,
                            comment: draft.comment
                        ).graphQLInput
                    )
                } ?? .none,
                tasting: tasting.map { draft in
                    .some(
                        TastingEntry(
                            consumedDate: draft.consumedDate.map { GraphQLHelpers.formatISO8601($0) },
                            // Zero stars travels as an explicit null: that is how a score is erased.
                            rating: draft.rating,
                            contacts: draft.contacts.names,
                            // An emptied comment travels as such: that is how it is erased.
                            tastingNotes: draft.tastingNotes
                        ).graphQLInput
                    )
                } ?? .none
            )
        )
    }

    /// Write the viewer's comment on a bottle, replacing theirs; nil erases it.
    /// Returns the sheet as saved.
    static func setComment(beverageId: String, text: String?) async throws -> UserWineDetail {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.SetWineCommentMutation(
                beverageId: beverageId,
                text: GraphQLHelpers.graphQLNullable(text)
            )
        )
        return mapDetail(data.setComment.fragments.wineDetailFields)
    }

    /// Save the viewer's own notes on a wine — a heart, a tasting, a
    /// recommendation — leaving the bottle itself alone. Works on a housemate's
    /// shared-cellar bottle too. Returns the sheet as saved.
    static func saveNotes(
        id: String,
        tasting: TastingEntry? = nil,
        recommendation: RecommendationEntry? = nil
    ) async throws -> UserWineDetail {
        try await save(
            id: id,
            VinariumGraphQL.BeverageSheetInput(
                recommendation: recommendation.map { .some($0.graphQLInput) } ?? .none,
                tasting: tasting.map { .some($0.graphQLInput) } ?? .none
            )
        )
    }

    private static func save(
        id: String,
        _ input: VinariumGraphQL.BeverageSheetInput
    ) async throws -> UserWineDetail {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.SaveWineSheetMutation(id: id, input: input)
        )
        return mapDetail(data.saveBeverageSheet.fragments.wineDetailFields)
    }
}

/// A tasting note as sent to the server. The server overlays the fields it
/// receives onto the existing note, so an absent field leaves the previous value in
/// place. An empty comment is sent verbatim rather than dropped: that is how the
/// user erases what they wrote. A rating of zero is sent as an explicit null, which
/// erases the score (a score runs from 1 to 5, so zero only ever means "none").
struct TastingEntry {
    var consumedDate: String?
    var rating: Int?
    var contacts: [String]?
    var tastingNotes: String?
    var favorite: Bool?

    var graphQLInput: VinariumGraphQL.TastingInput {
        VinariumGraphQL.TastingInput(
            consumedDate: GraphQLHelpers.graphQLNullable(consumedDate),
            contacts: GraphQLHelpers.graphQLNullable(contacts),
            favorite: GraphQLHelpers.graphQLNullable(favorite),
            rating: rating.map { $0 == 0 ? .null : .some($0) } ?? .none,
            tastingNotes: tastingNotes.map { .some($0) } ?? .none
        )
    }
}

/// Who recommended a wine, and what they said.
struct RecommendationEntry {
    var recommenderName: String?
    var comment: String?

    var graphQLInput: VinariumGraphQL.RecommendationInput {
        VinariumGraphQL.RecommendationInput(
            comment: GraphQLHelpers.graphQLNullable(comment),
            recommenderName: GraphQLHelpers.graphQLNullable(recommenderName)
        )
    }
}

// MARK: - Mapping helpers

private func graphQLColor(_ color: WineColor) -> GraphQLEnum<VinariumGraphQL.WineColor> {
    color.graphQLValue
}

private extension WinesShowcase.Kind {
    var graphQLValue: VinariumGraphQL.BeverageKind {
        switch self {
        case .red: .red
        case .white: .white
        case .rose: .rose
        case .sparkling: .sparkling
        case .sweet: .sweet
        case .beer: .beer
        case .spirit: .spirit
        case .sake: .sake
        case .cider: .cider
        case .other: .other
        }
    }
}

private extension WineSort {
    var graphQLValue: VinariumGraphQL.BeverageSort {
        switch self {
        case .recent: .updatedAt
        case .rating: .rating
        case .price: .price
        case .vintage: .vintage
        case .region: .region
        }
    }
}

private func mapDetail(_ w: VinariumGraphQL.WineDetailFields) -> UserWineDetail {
    let details = w.details?.asWineDetails
    return UserWineDetail(
        id: w.id,
        name: w.name,
        beverageType: BeverageType(graphql: w.beverageType),
        color: details?.color.map { WineColor(graphql: $0) },
        subtype: w.subtype.flatMap { BeverageSubtype(graphql: $0) },
        domain: w.producer,
        vintage: details?.vintage,
        appellation: details?.appellation,
        cuvee: details?.cuvee,
        region: w.region,
        country: w.country,
        grapeVarieties: details?.grapeVarieties ?? [],
        alcoholContent: w.alcoholContent,
        classification: details?.classification,
        purchasePrice: w.purchase?.price,
        purchaseDate: w.purchase?.date,
        drinkFrom: details?.drinkWindow?.from,
        drinkUntil: details?.drinkWindow?.until,
        notes: w.notes,
        giftedBy: w.gift?.received?.from,
        createdAt: GraphQLHelpers.parseISO8601(w.createdAt) ?? Date(),
        updatedAt: GraphQLHelpers.parseISO8601(w.updatedAt) ?? Date(),
        cellar: w.cellar.map {
            CellarInfo(
                row: $0.rowLabel,
                col: $0.colLabel,
                dateIn: GraphQLHelpers.parseISO8601($0.createdAt) ?? Date(),
                dateOut: nil,
                cellarId: $0.cellarId,
                rowIndex: $0.row,
                colIndex: $0.col,
                hasSlot: $0.hasSlot
            )
        },
        consumption: w.consumption.map {
            ConsumptionInfo(
                consumedDate: $0.consumedDate.flatMap { GraphQLHelpers.parseISO8601($0) },
                rating: $0.rating,
                tastingNotes: $0.tastingNotes,
                contacts: $0.contacts,
                favorite: $0.favorite
            )
        },
        // GiftInfo carries the "given" facet; the "received from" provenance lives in
        // giftedBy above.
        gift: w.gift?.given.map {
            GiftInfo(
                giftedDate: GraphQLHelpers.parseISO8601($0.date) ?? Date(),
                recipientName: $0.recipientName
            )
        },
        recommendation: w.recommendation.map {
            RecommendationInfo(
                recommenderName: $0.recommenderName,
                comment: $0.comment
            )
        },
        latitude: w.place?.latitude,
        longitude: w.place?.longitude,
        placeName: w.place?.name,
        isMine: w.isMine,
        ownerName: w.ownerName,
        attachments: w.attachments.compactMap {
            BeverageAttachment(fields: $0.fragments.beverageAttachmentFields)
        },
        labelFamily: BottleArtwork.LabelFamily(graphql: w.labelFamily),
        labelTraits: BottleArtwork.LabelTraits(w.labelTraits?.fragments.labelTraitsFields),
        moves: w.history.compactMap { event in
            guard let date = GraphQLHelpers.parseISO8601(event.date) else { return nil }
            return CellarMove(
                kind: event.type == .out ? .removed : .placed,
                date: date,
                place: .journal(event.position, hasSlot: event.hasSlot, cellarName: event.cellarName),
                byName: event.actor.isMine ? nil : event.actor.displayName,
                cellar: MovementCellar(id: event.cellarId, name: event.cellarName)
            )
        },
        opinions: w.opinions.map { WineOpinion(fields: $0.fragments.wineOpinionFields) },
        cuveeSlots: w.cuveeSlots.map {
            CuveeSlot(
                beverageId: $0.beverageId, cellarId: $0.cellarId,
                row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel,
                hasSlot: $0.hasSlot
            )
        },
        priceTrend: w.priceTrend.flatMap { trend in
            PriceTrend(points: trend.points.compactMap { point in
                GraphQLHelpers.parseISO8601(point.at).map { .init(price: point.price, date: $0) }
            })
        }
    )
}

extension WineOpinion {
    init(fields o: VinariumGraphQL.WineOpinionFields) {
        self.init(
            isMine: o.isMine,
            authorName: o.authorName,
            comment: o.comment,
            rating: o.rating,
            favorite: o.favorite,
            saidAt: o.saidAt.flatMap { GraphQLHelpers.parseISO8601($0) }
        )
    }
}

private func addWineInput(from r: CreateWineRequest) -> VinariumGraphQL.AddBeverageInput {
    VinariumGraphQL.AddBeverageInput(
        alcoholContent: GraphQLHelpers.graphQLNullable(r.alcoholContent),
        appellation: GraphQLHelpers.graphQLNullable(r.appellation),
        beverageType: .some(r.beverageType.graphQLValue),
        classification: GraphQLHelpers.graphQLNullable(r.classification),
        color: r.color.map { .some(graphQLColor($0)) } ?? .none,
        country: GraphQLHelpers.graphQLNullable(r.country),
        cuvee: GraphQLHelpers.graphQLNullable(r.cuvee),
        drinkFrom: GraphQLHelpers.graphQLNullable(r.drinkFrom),
        drinkUntil: GraphQLHelpers.graphQLNullable(r.drinkUntil),
        giftedBy: GraphQLHelpers.graphQLNullable(r.giftedBy),
        grapeVarieties: GraphQLHelpers.graphQLNullable(r.grapeVarieties),
        labelTraits: r.labelTraits.map { .some($0.graphQLInput) } ?? .none,
        latitude: GraphQLHelpers.graphQLNullable(r.latitude),
        longitude: GraphQLHelpers.graphQLNullable(r.longitude),
        name: r.name,
        notes: GraphQLHelpers.graphQLNullable(r.notes),
        placeName: GraphQLHelpers.graphQLNullable(r.placeName),
        producer: GraphQLHelpers.graphQLNullable(r.domain),
        purchaseDate: GraphQLHelpers.graphQLNullable(r.purchaseDate),
        purchasePrice: GraphQLHelpers.graphQLNullable(r.purchasePrice),
        region: GraphQLHelpers.graphQLNullable(r.region),
        subtype: r.subtype.map { .some($0.graphql) } ?? .none,
        vintage: GraphQLHelpers.graphQLNullable(r.vintage)
    )
}

private func updateWineInput(from r: UpdateWineRequest) -> VinariumGraphQL.UpdateBeverageInput {
    // `.null` erases server-side, `.none` leaves the stored value alone. Every
    // field the user emptied is listed in `cleared`, which is the whole difference
    // between "I did not touch this" and "take this away".
    func field<T>(_ name: ClearedWineField, _ value: GraphQLNullable<T>) -> GraphQLNullable<T> {
        r.cleared.contains(name) ? .null : value
    }

    return VinariumGraphQL.UpdateBeverageInput(
        alcoholContent: field(.alcoholContent, GraphQLHelpers.graphQLNullable(r.alcoholContent)),
        appellation: field(.appellation, GraphQLHelpers.graphQLNullable(r.appellation)),
        beverageType: r.beverageType.map { .some($0.graphQLValue) } ?? .none,
        classification: field(.classification, GraphQLHelpers.graphQLNullable(r.classification)),
        color: r.color.map { .some(graphQLColor($0)) } ?? .none,
        country: field(.country, GraphQLHelpers.graphQLNullable(r.country)),
        cuvee: field(.cuvee, GraphQLHelpers.graphQLNullable(r.cuvee)),
        drinkFrom: field(.drinkFrom, GraphQLHelpers.graphQLNullable(r.drinkFrom)),
        drinkUntil: field(.drinkUntil, GraphQLHelpers.graphQLNullable(r.drinkUntil)),
        giftedBy: field(.giftedBy, GraphQLHelpers.graphQLNullable(r.giftedBy)),
        grapeVarieties: field(.grapeVarieties, GraphQLHelpers.graphQLNullable(r.grapeVarieties)),
        latitude: field(.latitude, GraphQLHelpers.graphQLNullable(r.latitude)),
        longitude: field(.longitude, GraphQLHelpers.graphQLNullable(r.longitude)),
        name: GraphQLHelpers.graphQLNullable(r.name),
        notes: field(.notes, GraphQLHelpers.graphQLNullable(r.notes)),
        placeName: field(.placeName, GraphQLHelpers.graphQLNullable(r.placeName)),
        producer: field(.producer, GraphQLHelpers.graphQLNullable(r.domain)),
        purchaseDate: field(.purchaseDate, GraphQLHelpers.graphQLNullable(r.purchaseDate)),
        purchasePrice: field(.purchasePrice, GraphQLHelpers.graphQLNullable(r.purchasePrice)),
        region: field(.region, GraphQLHelpers.graphQLNullable(r.region)),
        subtype: r.subtype.map { .some($0.graphql) } ?? (r.cleared.contains(.subtype) ? .null : .none),
        vintage: field(.vintage, GraphQLHelpers.graphQLNullable(r.vintage))
    )
}
