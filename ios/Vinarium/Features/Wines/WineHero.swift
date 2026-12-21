import SwiftUI

extension WineDetailPage.Content.Hero {
    /// The hero, from the loaded wine or from the row it was tapped on: one path, so
    /// the bottle and its words do not move when the wine answers.
    static func of(_ wine: WineSheetPreview) -> Self {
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
}
