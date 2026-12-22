import CoreGraphics
import Foundation

/// One wine found on a photo of several bottles: the bottles of the photo that
/// carry the same label, gathered on one line of the checklist. Nothing is
/// enriched nor saved yet; the reader ticks, counts and corrects it first.
struct DetectedWine: Identifiable, Sendable {
    /// Its place on the checklist, stable for the life of the list.
    let id: Int
    var label: ScanResult
    /// The bottles to add; starts at what the photo shows.
    var count: Int
    /// Where each of its bottles stands, as fractions of the photo sent.
    let boxes: [CGRect]
    /// The reader's bottles of this wine already standing in a cellar.
    let inCellar: Int

    /// A label the model could not read cannot be added until the reader names it.
    var isNamed: Bool {
        label.recognized && !label.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// The producer and the vintage, the line under the name; the appellation
    /// stands in for a vintage the label does not carry.
    var details: String? {
        let producer = label.domain?.trimmingCharacters(in: .whitespaces)
        let year = label.vintage.map { String($0) } ?? label.appellation ?? label.region
        let parts = [producer?.isEmpty == true ? nil : producer, year].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The box the checklist cuts the row's picture from: its first bottle.
    var firstBox: CGRect? { boxes.first }
}

/// One bottle written by the add, to place in a cellar one after another.
struct AddedBottle: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
    let beverageType: BeverageType
    let color: WineColor?
    let vintage: Int?
}

/// What the closing screen lists: one line per wine, with where its bottles went.
struct PlacedWine: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
    let beverageType: BeverageType
    let color: WineColor?
    let bottles: Int
    /// Where the bottles went, in placement order; empty when every bottle waits outside.
    let positions: [BottlePlace]
}

extension ScanResult {
    /// The label as the reader corrected it on the checklist: what they typed
    /// wins, the rest of the reading stays.
    func corrected(name: String, domain: String?, vintage: Int?, color: WineColor?) -> ScanResult {
        ScanResult(
            recognized: true,
            name: name,
            beverageType: beverageType,
            domain: domain,
            vintage: vintage,
            appellation: appellation,
            cuvee: cuvee,
            region: region,
            country: country,
            color: beverageType == .wine ? color : nil,
            subtype: subtype,
            grapeVarieties: grapeVarieties,
            alcoholContent: alcoholContent,
            classification: classification,
            drinkFrom: drinkFrom,
            drinkUntil: drinkUntil,
            estimatedPrice: estimatedPrice,
            labelTraits: labelTraits
        )
    }
}
