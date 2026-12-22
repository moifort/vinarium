import Foundation

/// The short form of a place, for a tile too narrow for a full address.
enum PlaceLabel {
    /// "38 Rue de Bellefond, 75009 Paris, France" gives "38 Rue de Bellefond",
    /// "Margaux, France" gives "Margaux". A street number set apart by a comma
    /// ("38, Rue de Bellefond, Paris") stays with its street.
    static func short(_ name: String) -> String {
        let parts = name
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard let first = parts.first else { return name }
        let isStreetNumber = first.first?.isNumber == true && first.count <= 6 && !first.contains(" ")
        return isStreetNumber && parts.count > 1 ? "\(first), \(parts[1])" : first
    }
}
