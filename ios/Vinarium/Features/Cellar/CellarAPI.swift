import Apollo
import Foundation

/// One page of cellar journal events. `endCursor` resumes the journal right
/// after the last event read, so a deeper page costs no more than the first.
struct HistoryPage {
    let events: [JournalMovement]
    let hasMore: Bool
    let endCursor: String?
}

/// One page of the cave's wines.
struct CuveesPage {
    let cuvees: [CellarCuvee]
    let hasMore: Bool
}

/// What the cave shows as it opens: the household's cellars and the first page of
/// each list.
struct CellarOverview {
    let cellars: [CellarSummary]
    let cuvees: CuveesPage
}

/// The whole grid of one cellar, as the placement and move screens draw it.
struct CellarGrid {
    /// Every cellar of the household, to switch the grid to another one.
    let cellars: [CellarSummary]
    let bottles: [CellarBottle]
    let rows: Int
    let cols: Int
    /// The suggested free slot, when it was asked for and the cellar is not full.
    let suggestion: CellarSuggestion?
    /// The cellar keeps no slots: its size means nothing.
    var isOpen = false
}

/// The cellar refusals the user can meet, in their words rather than the server's.
enum CellarError: LocalizedError {
    case premiumRequired
    case tooManyCellars
    case notEmpty
    case slotTaken

    var errorDescription: String? {
        switch self {
        case .premiumRequired:
            String(localized: "Plusieurs caves sont réservées à Vinarium Premium.")
        case .tooManyCellars:
            String(localized: "Un foyer compte au plus dix caves.")
        case .notEmpty:
            String(localized: "Une cave ne peut être supprimée qu'une fois vide.")
        case .slotTaken:
            String(localized: "Cet emplacement vient d'être occupé.")
        }
    }
}

enum CellarAPI {
    /// The household's cellars, the primary first.
    static func cellars() async throws -> [CellarSummary] {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.CellarsQuery()
        )
        return data.cellars.map { CellarSummary(fields: $0.fragments.cellarFields) }
    }

    /// A cellar without slots: a name is all it takes.
    static func createOpen(name: String) async throws -> CellarSummary {
        let data = try await translatingErrors {
            try await GraphQLHelpers.perform(
                GraphQLClient.shared.apollo,
                mutation: VinariumGraphQL.CreateCellarMutation(
                    name: name,
                    layout: .some(.case(.open)),
                    rows: .none,
                    cols: .none,
                    zones: .none
                )
            )
        }
        return CellarSummary(fields: data.createCellar.fragments.cellarFields)
    }

    static func create(name: String, rows: Int, cols: Int, zones: Int) async throws -> CellarSummary {
        let data = try await translatingErrors {
            try await GraphQLHelpers.perform(
                GraphQLClient.shared.apollo,
                mutation: VinariumGraphQL.CreateCellarMutation(
                    name: name,
                    layout: .some(.case(.grid)),
                    rows: .some(Int32(rows)),
                    cols: .some(Int32(cols)),
                    zones: .some(Int32(zones))
                )
            )
        }
        return CellarSummary(fields: data.createCellar.fragments.cellarFields)
    }

    static func rename(id: String, name: String) async throws -> CellarSummary {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.RenameCellarMutation(id: id, name: name)
        )
        return CellarSummary(fields: data.renameCellar.fragments.cellarFields)
    }

    /// Deletes an empty cellar; refused while a bottle stands in it.
    static func delete(id: String) async throws {
        _ = try await translatingErrors {
            try await GraphQLHelpers.perform(
                GraphQLClient.shared.apollo,
                mutation: VinariumGraphQL.DeleteCellarMutation(id: id)
            )
        }
    }

    /// `cellarId` nil reads every cellar; `search` keeps the wines whose every word
    /// is found.
    static func overview(cuveesLimit: Int, cellarId: String? = nil, search: String? = nil) async throws -> CellarOverview {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.CellarOverviewQuery(
                cuveesLimit: .some(Int32(cuveesLimit)),
                cellarId: GraphQLHelpers.graphQLNullable(cellarId),
                search: GraphQLHelpers.graphQLNullable(search)
            )
        )
        return CellarOverview(
            cellars: data.cellars.map { CellarSummary(fields: $0.fragments.cellarFields) },
            cuvees: CuveesPage(
                cuvees: data.cellarCuvees.items.map { cuvee($0.fragments.cellarCuveeFields) },
                hasMore: data.cellarCuvees.hasMore
            )
        )
    }

    /// The page of wines following the one keyed `after`.
    static func getCuvees(limit: Int, after: String?, cellarId: String? = nil, search: String? = nil) async throws -> CuveesPage {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.CellarCuveesQuery(
                limit: .some(Int32(limit)),
                after: GraphQLHelpers.graphQLNullable(after),
                cellarId: GraphQLHelpers.graphQLNullable(cellarId),
                search: GraphQLHelpers.graphQLNullable(search)
            )
        )
        return CuveesPage(
            cuvees: data.cellarCuvees.items.map { cuvee($0.fragments.cellarCuveeFields) },
            hasMore: data.cellarCuvees.hasMore
        )
    }

    static func getHistory(limit: Int, after: String?) async throws -> HistoryPage {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.CellarHistoryQuery(
                limit: .some(Int32(limit)), after: GraphQLHelpers.graphQLNullable(after)
            )
        )
        return HistoryPage(
            events: data.journalEvents.items.compactMap { event($0.fragments.journalEventFields, cellarID: $0.cellarId) },
            hasMore: data.journalEvents.hasMore,
            endCursor: data.journalEvents.endCursor
        )
    }

    static func getLegacyHistory(limit: Int, after: String?) async throws -> HistoryPage {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.LegacyCellarHistoryQuery(
                limit: .some(Int32(limit)), after: GraphQLHelpers.graphQLNullable(after)
            )
        )
        return HistoryPage(
            events: data.journalEvents.items.compactMap { event($0.fragments.journalEventFields, cellarID: nil) },
            hasMore: data.journalEvents.hasMore,
            endCursor: data.journalEvents.endCursor
        )
    }

    // Apollo Server normally returns a validation failure as HTTP 400, which
    // ResponseCodeInterceptor rejects before GraphQLHelpers can unwrap it.
    static func missingJournalCellarID(_ error: Error) -> Bool {
        if let http = error as? ResponseCodeInterceptor.ResponseCodeError, http.response.statusCode == 400 {
            return missingJournalCellarID(in: http.chunk)
        }
        guard case let APIError.domain(code, messages) = error,
              code == "GRAPHQL_VALIDATION_FAILED", messages.count == 1 else { return false }
        return messages[0].hasPrefix(missingField)
    }

    private static let missingField = #"Cannot query field "cellarId" on type "JournalEvent"."#

    static func missingJournalCellarID(in data: Data) -> Bool {
        guard let response = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let errors = response["errors"] as? [[String: Any]], errors.count == 1,
              let info = errors[0]["extensions"] as? [String: Any],
              info["code"] as? String == "GRAPHQL_VALIDATION_FAILED",
              let message = errors[0]["message"] as? String else { return false }
        return message.hasPrefix(missingField)
    }

    /// Every bottle of a cellar (the primary one when `cellarId` is nil) with the
    /// grid size, and the suggested free slot when placing a bottle — one round trip.
    static func grid(withSuggestion: Bool, cellarId: String? = nil) async throws -> CellarGrid {
        let data = try await GraphQLHelpers.fetch(
            GraphQLClient.shared.apollo,
            query: VinariumGraphQL.CellarGridQuery(
                withSuggestion: withSuggestion,
                cellarId: GraphQLHelpers.graphQLNullable(cellarId)
            )
        )
        let cellars = data.cellars.map { CellarSummary(fields: $0.fragments.cellarFields) }
        let shown = cellars.first { $0.id == cellarId } ?? cellars.first(where: \.isPrimary)
        return CellarGrid(
            cellars: cellars,
            bottles: data.cellarBottles.items.map { bottle($0.fragments.cellarBottleFields) },
            rows: Int(data.cellarInfo.rows),
            cols: Int(data.cellarInfo.cols),
            suggestion: data.suggestCellarPosition.map {
                CellarSuggestion(row: $0.rowLabel, col: $0.colLabel)
            },
            isOpen: shown?.isOpen == true
        )
    }

    /// Puts a bottle in a cellar without slots.
    static func place(wineId: String, inOpenCellar cellarId: String) async throws {
        _ = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.PlaceBottleMutation(
                beverageId: wineId, row: .none, col: .none, cellarId: .some(cellarId)
            )
        )
    }

    /// Moves a bottle to a cellar without slots; nothing comes back in exchange.
    static func move(wineId: String, toOpenCellar cellarId: String) async throws {
        _ = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.MoveBottleMutation(
                beverageId: wineId, row: .none, col: .none, cellarId: .some(cellarId)
            )
        )
    }

    /// Place a bottle at a grid slot named the way the UI shows it: row "A", column 1,
    /// in the given cellar or the primary one.
    static func place(
        wineId: String,
        rowLabel: String,
        colLabel: Int,
        cellarId: String? = nil
    ) async throws {
        let (row, col) = gridIndices(rowLabel: rowLabel, colLabel: colLabel)
        _ = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.PlaceBottleMutation(
                beverageId: wineId,
                row: .some(row),
                col: .some(col),
                cellarId: GraphQLHelpers.graphQLNullable(cellarId)
            )
        )
    }

    /// Move a bottle to a grid slot named the way the UI shows it: row "A", column 1,
    /// in the given cellar or its own.
    static func move(
        wineId: String,
        rowLabel: String,
        colLabel: Int,
        cellarId: String? = nil
    ) async throws {
        let (row, col) = gridIndices(rowLabel: rowLabel, colLabel: colLabel)
        _ = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.MoveBottleMutation(
                beverageId: wineId,
                row: .some(row),
                col: .some(col),
                cellarId: GraphQLHelpers.graphQLNullable(cellarId)
            )
        )
    }

    private static func translatingErrors<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch let error as APIError {
            switch error.domainCode {
            case "PREMIUM_REQUIRED": throw CellarError.premiumRequired
            case "TOO_MANY_CELLARS": throw CellarError.tooManyCellars
            case "CELLAR_NOT_EMPTY": throw CellarError.notEmpty
            default: throw error
            }
        }
    }

    static func remove(
        wineId: String,
        consumedDate: String? = nil,
        rating: Int? = nil,
        tastingNotes: String? = nil,
        contacts: [String]? = nil
    ) async throws {
        let input = VinariumGraphQL.ConsumptionInput(
            consumedDate: GraphQLHelpers.graphQLNullable(consumedDate),
            contacts: GraphQLHelpers.graphQLNullable(contacts),
            favorite: .none,
            rating: GraphQLHelpers.graphQLNullable(rating),
            tastingNotes: GraphQLHelpers.graphQLNullable(tastingNotes)
        )
        _ = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.ConsumeBottleMutation(beverageId: wineId, input: input)
        )
    }

    static func gift(
        wineId: String,
        giftedDate: String,
        recipientName: String?
    ) async throws {
        let input = VinariumGraphQL.GiftInput(
            giftedDate: giftedDate,
            recipientName: GraphQLHelpers.graphQLNullable(recipientName)
        )
        _ = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.GiftBottleMutation(beverageId: wineId, input: input)
        )
    }
}

/// The grid indices behind a slot's labels. Both axes are labelled for reading and
/// stored 0-based: the server mirrors rowLabel = String.fromCharCode(65 + row) and
/// colLabel = col + 1, so "A" -> 0 and column 1 -> 0. Converting the row alone would
/// shift every bottle one column to the right of the slot that was picked.
private func gridIndices(rowLabel: String, colLabel: Int) -> (row: Int32, col: Int32) {
    let rowScalar = rowLabel.unicodeScalars.first.map { Int($0.value) - 65 } ?? 0
    return (Int32(max(0, rowScalar)), Int32(max(0, colLabel - 1)))
}

private func bottle(_ b: VinariumGraphQL.CellarBottleFields) -> CellarBottle {
    CellarBottle(
        wineId: b.beverageId,
        cellarId: b.cellarId,
        wine: wine(b.wine.fragments.cellarWineFields),
        rowLabel: b.rowLabel,
        colLabel: b.colLabel,
        hasSlot: b.hasSlot,
        createdAt: GraphQLHelpers.parseISO8601(b.createdAt) ?? Date(),
        ownerName: b.owner.isMine ? nil : b.owner.displayName
    )
}

private func cuvee(_ c: VinariumGraphQL.CellarCuveeFields) -> CellarCuvee {
    CellarCuvee(
        key: c.key,
        wine: wine(c.wine.fragments.cellarWineFields),
        slots: c.slots.map {
            CuveeSlot(
                beverageId: $0.beverageId, cellarId: $0.cellarId,
                row: $0.row, col: $0.col, rowLabel: $0.rowLabel, colLabel: $0.colLabel,
                hasSlot: $0.hasSlot
            )
        }
    )
}

private func wine(_ w: VinariumGraphQL.CellarWineFields) -> Wine {
    let details = w.details?.asWineDetails
    return Wine(
        id: w.id,
        name: w.name,
        beverageType: BeverageType(graphql: w.beverageType),
        color: details?.color.map { WineColor(graphql: $0) },
        subtype: w.subtype.flatMap { BeverageSubtype(graphql: $0) },
        domain: w.producer,
        vintage: details?.vintage,
        appellation: details?.appellation,
        region: w.region,
        country: w.country,
        classification: details?.classification,
        purchasePrice: w.purchase?.price,
        drinkFrom: details?.drinkWindow?.from,
        drinkUntil: details?.drinkWindow?.until,
        isFavorite: w.consumption?.favorite ?? false,
        isInCellar: true,
        labelFamily: BottleArtwork.LabelFamily(graphql: w.labelFamily),
        labelTraits: BottleArtwork.LabelTraits(w.labelTraits?.fragments.labelTraitsFields),
        createdAt: Date(),
        updatedAt: Date()
    )
}

private func event(_ e: VinariumGraphQL.JournalEventFields, cellarID: String?) -> JournalMovement? {
    let type: String
    switch e.type {
    case .case(.in): type = "in"
    case .case(.out): type = "out"
    case .case(.scan), .unknown: return nil
    }
    guard let date = GraphQLHelpers.parseISO8601(e.date) else { return nil }
    return JournalMovement(
        wine: DashboardHistoryEvent(
            type: type, date: date, wineId: e.beverageId, wineName: e.beverageName,
            wineBeverageType: BeverageType(graphql: e.wineBeverageType),
            wineSubtype: e.wineSubtype.flatMap { BeverageSubtype(graphql: $0) },
            wineColor: e.wineColor.map { WineColor(graphql: $0) }, wineVintage: e.wineVintage,
            place: .journal(e.position, hasSlot: e.hasSlot, cellarName: e.cellarName),
            rating: nil, memberName: e.actor.isMine ? nil : e.actor.displayName, producer: e.beverageProducer,
            labelFamily: BottleArtwork.LabelFamily(graphql: e.wineLabelFamily),
            labelTraits: BottleArtwork.LabelTraits(e.wineLabelTraits?.fragments.labelTraitsFields),
            price: e.winePrice
        ),
        actorID: e.actor.userId, cellarID: cellarID, cellarName: e.cellarName
    )
}
