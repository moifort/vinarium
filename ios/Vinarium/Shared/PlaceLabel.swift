import Foundation

/// The short forms of a place, for a tile too narrow for a full address.
enum PlaceLabel {
    /// "38 Rue de Bellefond, 75009 Paris, France" gives "38 Rue de Bellefond",
    /// "Margaux, France" gives "Margaux". A street number set apart by a comma
    /// ("38, Rue de Bellefond, Paris") stays with its street.
    static func short(_ name: String) -> String {
        split(name)?.head ?? name
    }

    /// The city of an address, without its postcode, state or country: "Paris".
    /// Nil when the name holds nothing more than its short form and a country.
    static func city(_ name: String) -> String? {
        guard var rest = split(name)?.rest else { return nil }
        if let last = rest.last, isCountry(last) { rest.removeLast() }
        return rest.reversed().lazy.map(withoutCodes).first { !$0.isEmpty }
    }

    private static func split(_ name: String) -> (head: String, rest: [String])? {
        let parts = name
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard let first = parts.first else { return nil }
        let isStreetNumber = first.first?.isNumber == true && first.count <= 6 && !first.contains(" ")
        if isStreetNumber, parts.count > 1 {
            return ("\(first), \(parts[1])", Array(parts.dropFirst(2)))
        }
        return (first, Array(parts.dropFirst()))
    }

    /// Drops postcodes ("75009", "SW1A 1AA") and state or province codes ("CA", "RM").
    private static func withoutCodes(_ part: String) -> String {
        part.split(separator: " ")
            .filter { word in
                !word.contains(where: \.isNumber) && !(word.count <= 3 && word.allSatisfy(\.isUppercase))
            }
            .joined(separator: " ")
    }

    /// Maps writes the country in the phone's language, or the app's.
    private static func isCountry(_ part: String) -> Bool {
        let locales = [Locale.current, Locale(identifier: "en")]
            + Bundle.main.preferredLocalizations.map(Locale.init(identifier:))
        return Locale.Region.isoRegions.contains { region in
            locales.contains {
                $0.localizedString(forRegionCode: region.identifier)?
                    .compare(part, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }
        }
    }
}
