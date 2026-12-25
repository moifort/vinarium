import Apollo
import Foundation

// A scanned label and the optional bottle details visible in the same photo.
// Older scans only have the paper and type. Each missing physical detail uses
// the beverage or region default, independently of the label design.
extension BottleArtwork {
    /// What a label looks like, as the scan read it off the photo.
    struct LabelTraits: Hashable, Codable, Sendable {
        enum Typeface: String, Codable, Sendable {
            case didone, garalde, script, slab, blackletter, hand
            case geometricSans = "geometric-sans"
            case humanistSans = "humanist-sans"
        }

        enum Emblem: String, Codable, Sendable {
            case castle, crest, keys, grapes, mountains, sun, stars, illustration, none
        }

        enum Shape: String, Codable, Sendable {
            case portrait, landscape, square, oval, shield, irregular
        }

        var paper: UInt32
        var ink: UInt32
        var accent: UInt32? = nil
        var metallic = false
        var typeface: Typeface
        var capitals = false
        var frame = false
        var band = false
        var emblem: Emblem = .none
        var shape: Shape = .portrait

        enum Silhouette: String, Codable, Sendable, CaseIterable {
            case bordeaux, burgundy, flute, provence, champagne, round, square, stubby, longneck
            case clavelin, alsace, mosel, taperedRose, rhone, prestige, port, antique
            case decanter, bourbon, apothecary, malt, vodka, rum, tequila, faceted
            case belgian, steinie, swingTop, trappist, largeBeer
        }

        enum Closure: String, Codable, Sendable {
            case capsule, wax, foil, screw, wood, crown, cage, cork, swing, stopper
        }

        var bottleShape: Silhouette?
        var glassColor: UInt32?
        var liquidColor: UInt32?
        var closure: Closure?
        var closureColor: UInt32?
        var ribbed: Bool?
        var thickBase: Bool?
        var neckBandColor: UInt32?
        var bodyWidth: Int?
        var neckWidth: Int?
        var shoulderStart: Int?
        var shoulderEnd: Int?
        var capsuleHeight: Int?
        var labelTop: Int?
        var labelHeight: Int?
        var labelWidth: Int?
        var embossed: Bool?
        var directPrint: Bool?
        var neckLabel: Bool?
        var unreadableLabel: Bool?

        /// How the top of the paper is cut.
        enum Cut: String, Codable, Sendable, CaseIterable {
            case straight, arched, crenellated, notched, scalloped, torn
        }

        enum BandPlace: String, Codable, Sendable, CaseIterable {
            case top, middle, bottom
        }

        var cut: Cut?
        var bandColor: UInt32?
        var bandPlace: BandPlace?
        /// Degrees the name climbs to the right, negative when it goes down.
        var titleSlant: Int?
        /// The name alone is in gold or silver.
        var titleMetallic: Bool?
    }
}

// MARK: - API

extension BottleArtwork.LabelTraits {
    init?(_ f: VinariumGraphQL.LabelTraitsFields?) {
        guard let f, let paper = Self.hex(f.paper), let ink = Self.hex(f.ink),
              let typeface = f.typeface.value.flatMap({ Typeface(graphql: $0) })
        else { return nil }
        self.init(
            paper: paper, ink: ink, accent: f.accent.flatMap(Self.hex), metallic: f.metallic,
            typeface: typeface, capitals: f.capitals, frame: f.frame, band: f.band,
            emblem: f.emblem.value.flatMap { Emblem(graphql: $0) } ?? .none,
            shape: f.shape.value.flatMap { Shape(graphql: $0) } ?? .portrait,
            bottleShape: f.bottleShape.flatMap { value in Silhouette.allCases.first { $0.rawValue.uppercased() == value.rawValue } },
            glassColor: f.glassColor.flatMap(Self.hex),
            liquidColor: f.liquidColor.flatMap(Self.hex),
            closure: f.closure.flatMap { Closure(rawValue: $0.rawValue.lowercased()) },
            closureColor: f.closureColor.flatMap(Self.hex),
            ribbed: f.ribbed, thickBase: f.thickBase,
            neckBandColor: f.neckBandColor.flatMap(Self.hex),
            bodyWidth: f.bodyWidth,
            neckWidth: f.neckWidth,
            shoulderStart: f.shoulderStart,
            shoulderEnd: f.shoulderEnd,
            capsuleHeight: f.capsuleHeight,
            labelTop: f.labelTop,
            labelHeight: f.labelHeight,
            labelWidth: f.labelWidth,
            embossed: f.embossed,
            directPrint: f.directPrint,
            neckLabel: f.neckLabel,
            unreadableLabel: f.unreadableLabel,
            cut: f.cut.flatMap { Cut(rawValue: $0.rawValue.lowercased()) },
            bandColor: f.bandColor.flatMap(Self.hex),
            bandPlace: f.bandPlace.flatMap { BandPlace(rawValue: $0.rawValue.lowercased()) },
            titleSlant: f.titleSlant,
            titleMetallic: f.titleMetallic
        )
    }

    /// The traits as `addBeverage` takes them back, unchanged.
    var graphQLInput: VinariumGraphQL.LabelTraitsInput {
        VinariumGraphQL.LabelTraitsInput(
            accent: accent.map { .some(Self.hexString($0)) } ?? .none,
            band: band,
            bandColor: bandColor.map { .some(Self.hexString($0)) } ?? .none,
            bandPlace: bandPlace.map { .some(GraphQLEnum(rawValue: $0.rawValue.uppercased())) } ?? .none,
            bodyWidth: bodyWidth.map { .some(Int32($0)) } ?? .none,
            bottleShape: bottleShape.map { .some(GraphQLEnum(rawValue: $0.rawValue.uppercased())) } ?? .none,
            capitals: capitals,
            capsuleHeight: capsuleHeight.map { .some(Int32($0)) } ?? .none,
            closure: closure.map { .some(GraphQLEnum(rawValue: $0.rawValue.uppercased())) } ?? .none,
            closureColor: closureColor.map { .some(Self.hexString($0)) } ?? .none,
            cut: cut.map { .some(GraphQLEnum(rawValue: $0.rawValue.uppercased())) } ?? .none,
            directPrint: directPrint.map { .some($0) } ?? .none,
            emblem: .case(emblem.graphql),
            embossed: embossed.map { .some($0) } ?? .none,
            frame: frame,
            glassColor: glassColor.map { .some(Self.hexString($0)) } ?? .none,
            ink: Self.hexString(ink),
            labelHeight: labelHeight.map { .some(Int32($0)) } ?? .none,
            labelTop: labelTop.map { .some(Int32($0)) } ?? .none,
            labelWidth: labelWidth.map { .some(Int32($0)) } ?? .none,
            liquidColor: liquidColor.map { .some(Self.hexString($0)) } ?? .none,
            metallic: metallic,
            neckBandColor: neckBandColor.map { .some(Self.hexString($0)) } ?? .none,
            neckLabel: neckLabel.map { .some($0) } ?? .none,
            neckWidth: neckWidth.map { .some(Int32($0)) } ?? .none,
            paper: Self.hexString(paper),
            ribbed: ribbed.map { .some($0) } ?? .none,
            shape: .case(shape.graphql),
            shoulderEnd: shoulderEnd.map { .some(Int32($0)) } ?? .none,
            shoulderStart: shoulderStart.map { .some(Int32($0)) } ?? .none,
            thickBase: thickBase.map { .some($0) } ?? .none,
            titleMetallic: titleMetallic.map { .some($0) } ?? .none,
            titleSlant: titleSlant.map { .some(Int32($0)) } ?? .none,
            typeface: .case(typeface.graphql),
            unreadableLabel: unreadableLabel.map { .some($0) } ?? .none
        )
    }

    static func hex(_ string: String) -> UInt32? {
        guard string.count == 7, string.hasPrefix("#") else { return nil }
        return UInt32(string.dropFirst(), radix: 16)
    }

    static func hexString(_ value: UInt32) -> String { String(format: "#%06x", value) }
}

extension BottleArtwork.LabelTraits.Typeface {
    init?(graphql: VinariumGraphQL.LabelTypeface) {
        switch graphql {
        case .didone: self = .didone
        case .garalde: self = .garalde
        case .script: self = .script
        case .geometricSans: self = .geometricSans
        case .humanistSans: self = .humanistSans
        case .slab: self = .slab
        case .blackletter: self = .blackletter
        case .hand: self = .hand
        }
    }

    var graphql: VinariumGraphQL.LabelTypeface {
        switch self {
        case .didone: .didone
        case .garalde: .garalde
        case .script: .script
        case .geometricSans: .geometricSans
        case .humanistSans: .humanistSans
        case .slab: .slab
        case .blackletter: .blackletter
        case .hand: .hand
        }
    }
}

extension BottleArtwork.LabelTraits.Emblem {
    init?(graphql: VinariumGraphQL.LabelEmblem) {
        switch graphql {
        case .castle: self = .castle
        case .crest: self = .crest
        case .keys: self = .keys
        case .grapes: self = .grapes
        case .mountains: self = .mountains
        case .sun: self = .sun
        case .stars: self = .stars
        case .illustration: self = .illustration
        case .none: self = .none
        }
    }

    var graphql: VinariumGraphQL.LabelEmblem {
        switch self {
        case .castle: .castle
        case .crest: .crest
        case .keys: .keys
        case .grapes: .grapes
        case .mountains: .mountains
        case .sun: .sun
        case .stars: .stars
        case .illustration: .illustration
        case .none: .none
        }
    }
}

extension BottleArtwork.LabelTraits.Shape {
    init?(graphql: VinariumGraphQL.LabelShape) {
        switch graphql {
        case .portrait: self = .portrait
        case .landscape: self = .landscape
        case .square: self = .square
        case .oval: self = .oval
        case .shield: self = .shield
        case .irregular: self = .irregular
        }
    }

    var graphql: VinariumGraphQL.LabelShape {
        switch self {
        case .portrait: .portrait
        case .landscape: .landscape
        case .square: .square
        case .oval: .oval
        case .shield: .shield
        case .irregular: .irregular
        }
    }
}

extension BottleArtwork.LabelFamily {
    /// The family the API names, nil for one this build does not draw yet.
    init?(graphql value: GraphQLEnum<VinariumGraphQL.LabelFamily>) {
        self.init(rawValue: value.rawValue.lowercased())
    }
}
