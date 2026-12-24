import CoreGraphics
import Foundation

/// The calls of a photo of several bottles: reading it, adding the bottles kept,
/// then placing them. The only file of the flow that sees Apollo types.
enum BottleScanAPI {
    /// Throws `APIError` with `PREMIUM_REQUIRED`, `QUOTA_EXHAUSTED` or
    /// `DAILY_LIMIT_REACHED` when the photo cannot be read.
    static func detect(jpeg: Data) async throws -> [DetectedWine] {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.DetectBottlesMutation(imageBase64: jpeg.base64EncodedString()),
            // A proposal: nothing reaches the cellar before `add`.
            changesData: false
        )
        return data.detectBottles.enumerated().map { index, wine in
            DetectedWine(
                id: index,
                label: ScanResult(wine.label.fragments.scanResultFields),
                count: wine.count,
                boxes: wine.boxes.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) },
                inCellar: wine.inCellar,
                cases: wine.cases
            )
        }
    }

    /// Writes the wines kept, one beverage per bottle, in the order sent.
    static func add(_ wines: [DetectedWine]) async throws -> [AddedBottle] {
        let data = try await GraphQLHelpers.perform(
            GraphQLClient.shared.apollo,
            mutation: VinariumGraphQL.AddDetectedBeveragesMutation(wines: wines.map(input))
        )
        return data.addDetectedBeverages.map { bottle in
            let details = bottle.details?.asWineDetails
            return AddedBottle(
                id: bottle.id,
                name: bottle.name,
                beverageType: BeverageType(graphql: bottle.beverageType),
                color: details?.color.map { WineColor(graphql: $0) },
                vintage: details?.vintage
            )
        }
    }

    static func plan(cellarId: String?) async throws -> CellarSlots? {
        do {
            let grid = try await CellarAPI.grid(withSuggestion: false, cellarId: cellarId)
            return CellarSlots(
                cellars: grid.cellars, isOpen: grid.isOpen, rows: grid.rows, columns: grid.cols,
                occupied: Set(grid.bottles.filter(\.hasSlot).map(\.position))
            )
        } catch let error as APIError where error.domainCode == "NOT_FOUND" && cellarId != nil {
            return nil
        }
    }

    static func place(_ bottleId: String, in spot: BottleSpot, isMove: Bool) async throws {
        switch (spot, isMove) {
        case let (.slot(row, column, cellarId), false):
            try await CellarAPI.place(wineId: bottleId, rowLabel: row, colLabel: column, cellarId: cellarId)
        case let (.slot(row, column, cellarId), true):
            try await CellarAPI.move(wineId: bottleId, rowLabel: row, colLabel: column, cellarId: cellarId)
        case let (.open(cellarId), false):
            try await CellarAPI.place(wineId: bottleId, inOpenCellar: cellarId)
        case let (.open(cellarId), true):
            try await CellarAPI.move(wineId: bottleId, toOpenCellar: cellarId)
        case let (.beside(cellarId), isMove):
            try await CellarAPI.place(wineId: bottleId, besideSlotsOf: cellarId, isMove: isMove)
        }
    }

    private static func input(_ wine: DetectedWine) -> VinariumGraphQL.KeptWineInput {
        let label = wine.label
        return VinariumGraphQL.KeptWineInput(
            alcoholContent: GraphQLHelpers.graphQLNullable(label.alcoholContent),
            appellation: GraphQLHelpers.graphQLNullable(label.appellation),
            beverageType: label.beverageType.graphQLValue,
            classification: GraphQLHelpers.graphQLNullable(label.classification),
            color: label.color.map { .some($0.graphQLValue) } ?? .none,
            count: Int32(wine.count),
            country: GraphQLHelpers.graphQLNullable(label.country),
            cuvee: GraphQLHelpers.graphQLNullable(label.cuvee),
            domain: GraphQLHelpers.graphQLNullable(label.domain),
            grapeVarieties: label.grapeVarieties.isEmpty ? .none : .some(label.grapeVarieties),
            labelTraits: label.labelTraits.map { .some($0.graphQLInput) } ?? .none,
            name: label.name.trimmingCharacters(in: .whitespacesAndNewlines),
            region: GraphQLHelpers.graphQLNullable(label.region),
            subtype: label.subtype.map { .some($0.graphql) } ?? .none,
            vintage: GraphQLHelpers.graphQLNullable(label.vintage.map { Int32($0) })
        )
    }
}
