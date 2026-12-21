import SwiftUI

extension BottleArtwork {
    /// Resolved from a single photo. All drawing inputs participate in both
    /// the bottle and rail bitmap cache keys through Style.
    struct ScannedBottle: Hashable {
        typealias Silhouette = LabelTraits.Silhouette
        typealias Closure = LabelTraits.Closure

        let traits: LabelTraits
        let silhouette: Silhouette
        let closure: Closure
        let glass: UInt32
        let liquid: UInt32?
        let cap: UInt32
        let thickBase: Bool

        init(traits: LabelTraits, type: BeverageType, subtype: BeverageSubtype?, color: WineColor?, fallback: Style) {
            self.traits = traits
            let shape: Silhouette
            let tint: UInt32
            let seal: Closure
            let contents: UInt32?
            switch type {
            case .beer:
                shape = [.triple, .brune, .blanche].contains(subtype) ? .stubby : .longneck
                tint = subtype == .pils ? 0x254319 : 0x502008
                seal = .crown
                contents = nil
            case .spirit:
                shape = subtype == .vodka ? .bordeaux : .round
                tint = subtype == .gin ? 0x207377 : 0xFFFFFF
                seal = [.vodka, .gin, .liqueur].contains(subtype) ? .screw : .wood
                contents = [.vodka, .gin, .eauDeVie, .tequila].contains(subtype) ? nil : 0xB75A10
            default:
                shape = switch fallback.shape {
                case .bordeaux: .bordeaux
                case .burgundy: .burgundy
                case .provence: .provence
                case .flute: .flute
                case .champagne: .champagne
                case .whisky: .round
                }
                tint = switch fallback.glass {
                case .green: 0x18251A
                case .olive: 0x55551B
                case .brown: 0x41200C
                case .pink, .gold, .amber: 0xFFFFFF
                }
                seal = shape == .champagne ? .foil : .capsule
                contents = switch color {
                case .rosé: 0xF5A78B
                case .white: 0xEDC973
                case .red: 0x60101B
                case nil: nil
                }
            }
            silhouette = traits.bottleShape ?? shape
            closure = traits.closure ?? seal
            glass = traits.glassColor ?? (traits.liquidColor == nil ? tint : 0xFFFFFF)
            liquid = traits.liquidColor ?? (glass == 0xFFFFFF ? contents : nil)
            thickBase = traits.thickBase ?? (type == .spirit)
            let defaultCap: UInt32 = switch closure {
            case .wood, .cork, .cage: 0x9E6939
            case .wax: 0x92202A
            case .crown, .foil: 0xD5A952
            case .screw: 0x373432
            case .capsule: fallback.capsule.tint
            }
            cap = traits.closureColor ?? defaultCap
        }

        var geometry: Geometry { Self.profiles[silhouette]! }

        /// Keep the paper below the shoulder and off the heel. The Provence
        /// waist needs a narrower label, even when the photo shows a wide band.
        var label: CGRect {
            let g = geometry
            let waist = silhouette == .provence
            let width = min(g.radius * (waist ? 1.38 : 1.98), traits.shape == .portrait ? 98 : 114)
            let top = waist ? 202 : g.shoulderEnd + 4
            let ideal: CGFloat = switch traits.shape {
            case .portrait: max(86, width * 1.18)
            case .landscape: width * 0.7
            case .square: width
            case .oval, .shield, .irregular: max(80, width * 1.1)
            }
            let height = min(273 - top, ideal)
            let center = min(273 - height / 2, max(top + height / 2, (top + 285) / 2))
            return CGRect(x: g.width / 2 - width / 2, y: center - height / 2, width: width, height: height)
        }

        static let profiles: [Silhouette: Geometry] = [
            .bordeaux: Geometry(38, 10.5, 8, 84, 114),
            .burgundy: Geometry(42, 10, 8, 69, 144, tapered: true),
            .flute: Geometry(27, 8.5, 8, 90, 174, tapered: true),
            .provence: Geometry(35, 9, 8, 70, 130, waist: true),
            .champagne: Geometry(45, 12, 8, 75, 156, tapered: true),
            .round: Geometry(55, 16, 44, 80, 110),
            .square: Geometry(65, 18, 44, 82, 106),
            .stubby: Geometry(49, 15, 54, 91, 131),
            .longneck: Geometry(39, 12, 20, 102, 143),
        ]

        struct Geometry {
            let width: CGFloat
            let radius: CGFloat
            let neck: CGFloat
            let shoulderStart: CGFloat
            let shoulderEnd: CGFloat
            let profile: BottleGlass.Profile
            var bounds: CGRect { profile.outline.boundingRect }

            init(_ radius: CGFloat, _ neck: CGFloat, _ top: CGFloat, _ start: CGFloat, _ end: CGFloat,
                 tapered: Bool = false, waist: Bool = false) {
                self.radius = radius
                self.neck = neck
                shoulderStart = start
                shoulderEnd = end
                let canvas = max(100, radius * 2 + 12)
                width = canvas
                let x = canvas / 2
                let span = end - start
                let c1 = start + span * (tapered ? 0.48 : 0.35)
                let c2 = end - span * (tapered ? 0.22 : 0.55)
                let path = Path { p in
                    p.move(to: CGPoint(x: x - neck, y: top))
                    p.addLine(to: CGPoint(x: x + neck, y: top))
                    p.addLine(to: CGPoint(x: x + neck, y: start))
                    p.addCurve(to: CGPoint(x: x + radius, y: end), control1: CGPoint(x: x + neck, y: c1),
                               control2: CGPoint(x: x + radius, y: c2))
                    if waist {
                        p.addCurve(to: CGPoint(x: x + radius, y: 232), control1: CGPoint(x: x + radius, y: 178),
                                   control2: CGPoint(x: x + radius - 19, y: 173))
                    }
                    p.addLine(to: CGPoint(x: x + radius, y: 284))
                    p.addQuadCurve(to: CGPoint(x: x + radius - 9, y: 294), control: CGPoint(x: x + radius, y: 294))
                    p.addQuadCurve(to: CGPoint(x: x - radius + 9, y: 294), control: CGPoint(x: x, y: 298))
                    p.addQuadCurve(to: CGPoint(x: x - radius, y: 284), control: CGPoint(x: x - radius, y: 294))
                    if waist {
                        p.addLine(to: CGPoint(x: x - radius, y: 232))
                        p.addCurve(to: CGPoint(x: x - radius, y: end), control1: CGPoint(x: x - radius + 19, y: 173),
                                   control2: CGPoint(x: x - radius, y: 178))
                    } else {
                        p.addLine(to: CGPoint(x: x - radius, y: end))
                    }
                    p.addCurve(to: CGPoint(x: x - neck, y: start), control1: CGPoint(x: x - radius, y: c2),
                               control2: CGPoint(x: x - neck, y: c1))
                    p.closeSubpath()
                }
                profile = BottleGlass.Profile(path: path, capsuleHeight: 55)
            }
        }
    }
}

private extension BottleArtwork.Capsule {
    var tint: UInt32 {
        switch self {
        case .black: 0x21201D
        case .bordeaux: 0x811A24
        case .cream: 0xEFE9D9
        case .gold, .champagne: 0xD7B45A
        case .white: 0xF8F6F0
        case .bronze: 0xB08A3C
        case .pink: 0xD8A7A0
        case .wood: 0x80502E
        case .navy: 0x1C2440
        case .green: 0x24502E
        case .terracotta: 0xA8442A
        }
    }
}
