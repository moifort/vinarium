import CoreGraphics
import Foundation

/// One wine found on a photo of several bottles: the bottles of the photo that
/// carry the same label, gathered on one line of the checklist. Nothing is
/// enriched nor saved yet; the reader counts, corrects or drops it first.
struct DetectedWine: Identifiable, Sendable {
    /// Its place on the checklist, stable for the life of the list.
    let id: Int
    var label: ScanResult
    /// The bottles to add; starts at what the photo shows.
    var count: Int
    /// Where each of its bottles stands, as fractions of the photo sent.
    let boxes: [CGRect]
    /// The reader's bottles of this wine already standing in a cellar.
    var inCellar: Int
    /// The wine cases of this wine; none when its bottles stand loose.
    let cases: Int
    /// The bottles the photo showed, whatever the reader makes of them since.
    let detected: Int
    /// Nothing on the case says how many bottles it holds: the reader has to.
    private(set) var needsCount: Bool

    init(id: Int, label: ScanResult, count: Int, boxes: [CGRect], inCellar: Int, cases: Int = 0) {
        self.id = id
        self.label = label
        self.count = count
        self.boxes = boxes
        self.inCellar = inCellar
        self.cases = cases
        detected = count
        needsCount = cases > 0 && label.caseSize == nil
    }

    /// The number the reader gives, which settles a case that did not say its own.
    mutating func setCount(_ count: Int) {
        self.count = count
        needsCount = false
    }

    /// A label the model could not read cannot be added until the reader names it.
    var isNamed: Bool {
        label.recognized && !label.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// The line under the name: the vintage and where the wine comes from, or what the
    /// drink is and its region.
    var details: String {
        let parts = label.beverageType == .wine
            ? [label.vintage.map { String($0) }, label.appellation ?? label.region]
            : [label.beverageType.kindLabel(label.subtype), label.region ?? label.country]
        let known = parts.compactMap(\.self).filter { !$0.isEmpty }
        return known.isEmpty ? label.beverageType.kindLabel(label.subtype) : known.joined(separator: " · ")
    }

    /// The producer, unless the name already carries it.
    var producer: String? { ProducerOverline.text(for: label.domain, name: label.name) }

    /// The bottle as the whole flow draws it, before and after it is written.
    var look: WineSheetPreview {
        WineSheetPreview(
            // Steady from the checklist to the last screen, so its glass never changes.
            id: "scan-\(id)",
            name: label.name,
            beverageType: label.beverageType,
            subtype: label.subtype,
            color: label.color,
            producer: label.domain,
            vintage: label.vintage,
            appellation: label.appellation,
            region: label.region,
            country: label.country,
            classification: label.classification,
            labelTraits: label.labelTraits
        )
    }
}

extension [DetectedWine] {
    /// "4 bouteilles et 1 caisse détectées": what the photo showed, the bottles of a case
    /// left to the case.
    var summary: String {
        let bottles = filter { $0.cases == 0 }.reduce(0) { $0 + $1.detected }
        let cases = reduce(0) { $0 + $1.cases }
        if cases == 0 { return String(localized: "\(bottles) bouteilles détectées") }
        if bottles == 0 { return String(localized: "\(cases) caisses détectées") }
        return String(
            localized: "\(String(localized: "\(bottles) bouteilles")) et \(String(localized: "\(cases) caisses")) détectées"
        )
    }
}

extension WineSheetPreview {
    /// The landscape shown while nothing is known of the bottles: the plain vineyard,
    /// whose light sky keeps the clock readable.
    static let unknownDrink = WineSheetPreview(id: "scan", name: "")
}

/// One bottle written by the add, to place in a cellar one after another.
struct AddedBottle: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
    let beverageType: BeverageType
    let color: WineColor?
    let vintage: Int?
}

/// One bottle to place, with the checklist line it came from.
struct BottleToPlace: Identifiable, Sendable {
    let id: String
    /// The same for every bottle of one wine.
    let line: Int
    let producer: String?
    let details: String
    let look: WineSheetPreview
    /// The wine cases its line came in; none for a loose bottle.
    var cases = 0
}

extension BottleToPlace {
    init(_ bottle: AddedBottle, of wine: DetectedWine) {
        self.init(id: bottle.id, line: wine.id, producer: wine.producer, details: wine.details, look: wine.look, cases: wine.cases)
    }

    /// A bottle that cannot be told which line it came from: its own line.
    init(_ bottle: AddedBottle, line: Int) {
        self.init(
            id: bottle.id, line: line, producer: nil,
            details: bottle.vintage.map { String($0) } ?? bottle.beverageType.label,
            look: WineSheetPreview(
                id: bottle.id, name: bottle.name, beverageType: bottle.beverageType,
                color: bottle.color, vintage: bottle.vintage
            )
        )
    }
}

/// Where a bottle goes: a slot of a cellar (nil for the primary one), a cellar without
/// slots, or beside the slots of a cellar that has them, in its case.
enum BottleSpot: Hashable, Sendable {
    case slot(row: String, column: Int, cellarId: String?)
    case open(cellarId: String)
    case beside(cellarId: String)

    var cellarId: String? {
        switch self {
        case let .slot(_, _, cellarId): cellarId
        case let .open(cellarId), let .beside(cellarId): cellarId
        }
    }
}

/// Where a bottle went.
struct BottlePlacement: Hashable, Sendable {
    let spot: BottleSpot
    let place: BottlePlace
    let cellarName: String
    /// It was set down with its case.
    var inCase = false
}

/// A cellar as the placement draws it: its size and the slots taken.
struct CellarSlots: Sendable {
    let cellars: [CellarSummary]
    let isOpen: Bool
    let rows: Int
    let columns: Int
    /// The slots taken, as "A2".
    var occupied: Set<String>

    /// Row by row, every slot of the cellar.
    var slots: [[String]] {
        (0 ..< max(rows, 0)).map { row in
            let letter = String(UnicodeScalar(UInt8(65 + min(row, 25))))
            return (0 ..< max(columns, 0)).map { "\(letter)\($0 + 1)" }
        }
    }

    /// The next free slot, in reading order.
    var firstFree: String? { slots.joined().first { !occupied.contains($0) } }
}

/// What the closing screen lists: one line per wine, with where its bottles went.
struct PlacedWine: Identifiable, Sendable {
    let id: String
    let producer: String?
    let look: WineSheetPreview
    let bottles: Int
    /// The wine cases its bottles came in.
    var cases = 0
    /// Where the bottles went, in placement order; empty when every bottle waits outside.
    let placements: [BottlePlacement]

    var outside: Int { bottles - placements.count }
}

/// What the reader changes of a bottle read wrong, or not read at all.
struct BottleCorrection: Equatable, Sendable {
    var type: BeverageType
    var name: String
    var producer: String
    var vintage: String
    var color: WineColor

    init(_ label: ScanResult) {
        type = label.beverageType
        name = label.recognized ? label.name : ""
        producer = label.domain ?? ""
        vintage = label.vintage.map { String($0) } ?? ""
        color = label.color ?? .red
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// A name, and a vintage that is a year when there is one.
    var isValid: Bool {
        !trimmedName.isEmpty && (type != .wine || vintage.isEmpty || (vintage.count == 4 && Int(vintage) ?? 0 >= 1800))
    }

    /// The label as corrected: what was typed wins, the rest of the reading stays, unless
    /// the drink is another one, whose origin and drawing were then read wrong too.
    func applied(to label: ScanResult) -> ScanResult {
        let sameType = type == label.beverageType
        let producer = producer.trimmingCharacters(in: .whitespacesAndNewlines)
        var traits = sameType ? label.labelTraits : nil
        if type == .wine, color != (label.color ?? .red) {
            // The glass and the wine seen through it were those of the other colour.
            traits?.glassColor = nil
            traits?.liquidColor = nil
        }
        return ScanResult(
            recognized: true,
            name: trimmedName,
            beverageType: type,
            domain: producer.isEmpty ? nil : producer,
            vintage: type == .wine ? Int(vintage) : nil,
            appellation: sameType ? label.appellation : nil,
            cuvee: sameType ? label.cuvee : nil,
            region: sameType ? label.region : nil,
            country: sameType ? label.country : nil,
            color: type == .wine ? color : nil,
            subtype: sameType ? label.subtype : nil,
            grapeVarieties: sameType ? label.grapeVarieties : [],
            alcoholContent: sameType ? label.alcoholContent : nil,
            classification: sameType ? label.classification : nil,
            drinkFrom: sameType ? label.drinkFrom : nil,
            drinkUntil: sameType ? label.drinkUntil : nil,
            estimatedPrice: sameType ? label.estimatedPrice : nil,
            labelTraits: traits,
            isCase: label.isCase,
            caseSize: label.caseSize
        )
    }
}
