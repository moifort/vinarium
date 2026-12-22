import Foundation

/// The cellar a scan was opened from: its bottles go there without asking which cellar.
struct ScanCellar: Equatable, Sendable {
    let cellar: CellarSummary
    /// Opened by the empty cellar's own button: the bottle can only be meant for it, so
    /// "just save" is not offered.
    var isMeantForIt = false
}
