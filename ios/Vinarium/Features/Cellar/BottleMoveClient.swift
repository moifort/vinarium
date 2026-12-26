import Foundation

/// What moving a bottle asks of the server.
struct BottleMoveClient: Sendable {
    /// One cellar as it stands now, the primary when nil. Nil once the cellar is gone.
    var grid: @Sendable (_ cellarId: String?) async throws -> MoveGrid?
    /// Puts a bottle at a place; the bottle standing there takes the one left.
    var move: @Sendable (_ bottleId: String, _ to: MovePlace) async throws -> Void
}

extension BottleMoveClient {
    static let live = BottleMoveClient(
        grid: { cellarId in
            do {
                return MoveGrid(try await CellarAPI.grid(withSuggestion: false, cellarId: cellarId), cellarId: cellarId)
            } catch let error as APIError where error.domainCode == "NOT_FOUND" && cellarId != nil {
                return nil
            }
        },
        move: { bottleId, place in
            if let slot = place.slot {
                try await CellarAPI.move(
                    wineId: bottleId, rowLabel: slot.rowLabel, colLabel: slot.colLabel, cellarId: place.cellarId
                )
            } else {
                try await CellarAPI.move(wineId: bottleId, toOpenCellar: place.cellarId)
            }
        }
    )
}
