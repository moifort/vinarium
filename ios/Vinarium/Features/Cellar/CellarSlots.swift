import Foundation

/// A slot of a cellar, named as it is read on it.
struct SlotTarget: Identifiable, Equatable, Sendable {
    let cellarId: String
    let cellarName: String
    let rowLabel: String
    let colLabel: Int

    var id: String { "\(cellarId)-\(position)" }
    /// "A2", as the server and the journal write it.
    var position: String { "\(rowLabel)\(colLabel)" }
    /// "A02", as the cave's tags read it.
    var label: String { Self.label(row: rowLabel, col: colLabel) }

    static func label(row: String, col: Int) -> String {
        "\(row)\(col < 10 ? "0" : "")\(col)"
    }
}
