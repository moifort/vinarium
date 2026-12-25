import SwiftUI

extension BottleArtwork {
    /// Resolved from a single photo. All drawing inputs participate in both
    /// the bottle and rail bitmap cache keys through Style.
    struct ScannedBottle: Hashable {
        typealias Silhouette = LabelTraits.Silhouette
        typealias Closure = LabelTraits.Closure

        let traits: LabelTraits
        var wineID: String?
        /// Filled only in the display copy of the style, before either bitmap cache
        /// is queried. A new crop of the same bottle gets its own raster.
        var labelPhoto: Data?
        var labelFingerprint: Data?
        let silhouette: Silhouette
        let closure: Closure
        let glass: UInt32
        /// What fills it, whatever the photo shows of its colour.
        let usualDrink: BottlePhotograph.Tint
        let cap: UInt32
        /// A sake's name runs down its narrow label.
        let isVertical: Bool

        struct Proportions: Hashable {
            let bodyWidth, neckWidth, shoulderStart, shoulderEnd, capsuleHeight: CGFloat?

            init(_ traits: LabelTraits) {
                bodyWidth = traits.bodyWidth.map { CGFloat($0) }
                neckWidth = traits.neckWidth.map { CGFloat($0) }
                shoulderStart = traits.shoulderStart.map { CGFloat($0) }
                shoulderEnd = traits.shoulderEnd.map { CGFloat($0) }
                capsuleHeight = traits.capsuleHeight.map { CGFloat($0) }
            }
        }

        let proportions: Proportions
        let geometry: Geometry

        init(id: String, traits: LabelTraits, type: BeverageType, subtype: BeverageSubtype?, color: WineColor?,
             family: LabelFamily, fallback: Style) {
            let hasPhoto = [.wine, .beer, .spirit].contains(type)
            wineID = !hasPhoto || traits.directPrint == true || traits.unreadableLabel == true ? nil : id
            isVertical = type == .sake && traits.shape == .portrait && traits.neckLabel != true
            var resolved = traits
            if traits.unreadableLabel == true {
                resolved.paper = fallback.look.paper
                resolved.ink = fallback.look.ink
                resolved.accent = fallback.look.accent
                resolved.frame = fallback.look.framed
                resolved.band = fallback.look.banded
            }
            self.traits = resolved
            let shape: Silhouette
            let tint: UInt32
            let seal: Closure
            switch type {
            case .beer:
                shape = switch subtype {
                case .triple: .largeBeer
                case .brune, .blanche: .steinie
                default: .longneck
                }
                tint = subtype == .pils ? 0x254319 : 0x502008
                seal = .crown
            case .spirit:
                shape = switch subtype {
                case .vodka: .vodka
                case .gin: .apothecary
                case .whisky: .malt
                case .rum: .rum
                case .tequila: .square
                default: .round
                }
                tint = subtype == .gin ? 0x207377 : 0xFFFFFF
                seal = [.vodka, .gin, .liqueur].contains(subtype) ? .screw : .wood
            case .cider:
                shape = .champagne
                tint = 0x34491F
                seal = .cage
            case .sake:
                shape = .flute
                tint = 0x1B5277
                seal = .screw
            case .other:
                shape = .bordeaux
                tint = 0xA9BFC5
                seal = .screw
            case .wine:
                if subtype == .vinJaune {
                    shape = .clavelin
                } else if subtype == .porto {
                    shape = .port
                } else if family == .rhone {
                    shape = .rhone
                } else if family == .alsace {
                    shape = .alsace
                } else if family == .germany {
                    shape = .mosel
                } else {
                    shape = switch fallback.shape {
                    case .bordeaux: .bordeaux
                    case .burgundy: .burgundy
                    case .provence: .provence
                    case .flute: .flute
                    case .champagne: .champagne
                    case .whisky: .round
                    }
                }
                tint = switch shape {
                case .clavelin, .port: 0x39200C
                default: switch fallback.glass {
                    case .green: 0x18251A
                    case .olive: 0x55551B
                    case .brown: 0x41200C
                    case .pink, .gold, .amber: 0xFFFFFF
                    }
                }
                seal = shape == .clavelin ? .wax : (shape == .champagne ? .foil : .capsule)
            }
            silhouette = traits.bottleShape ?? shape
            proportions = Proportions(traits)
            geometry = Geometry(
                silhouette: silhouette, proportions: proportions,
                contour: traits.bottleShape == nil
                    ? BottleContour(usualFor: type, subtype: subtype) ?? BottleContour(observed: shape, type: type)
                    : BottleContour(observed: silhouette, type: type)
            )
            let defaultClosure: Closure = switch silhouette {
            case .decanter: .stopper
            case .swingTop: .swing
            case .champagne, .prestige: [.beer, .cider].contains(type) ? .cage : .foil
            case .largeBeer: .cage
            case .clavelin: .wax
            default: seal
            }
            closure = traits.closure ?? defaultClosure
            glass = traits.glassColor ?? (traits.liquidColor == nil ? tint : 0xFFFFFF)
            usualDrink = BottleArtwork.tint(of: type, subtype: subtype, color: color, family: family)
            let defaultCap: UInt32 = switch closure {
            case .wood, .cork, .cage: 0x9E6939
            case .swing: 0xEFEFE9
            case .stopper: 0xD6B782
            case .wax: silhouette == .clavelin ? 0xF1E2C1 : 0x92202A
            case .crown, .foil: 0xD5A952
            case .screw: 0x373432
            case .capsule: fallback.capsule.foil.colour
            }
            cap = traits.closureColor ?? defaultCap
        }

        /// Percentages are measured in the visible bottle, excluding the canvas
        /// margins. Clip even valid measurements to the usable part of this model.
        var label: CGRect {
            let g = geometry
            let collar = traits.neckLabel == true
            let top = collar ? g.top + 13 : g.labelTop
            let bottom = collar ? g.shoulderStart : g.labelBottom
            let room = max(1, bottom - top)
            let radius = collar ? g.neck * (silhouette == .swingTop ? 1.28 : 0.96) : g.labelRadius
            let defaultWidth: CGFloat = switch (silhouette, traits.shape) {
            case (.decanter, .oval): 0.39
            case (.taperedRose, .oval): 0.43
            case (_, .portrait): 0.9
            case (_, .oval): 0.8
            default: 0.98
            }
            let ratio = traits.labelWidth.map { CGFloat($0) / 100 } ?? defaultWidth
            let width = min(radius * 2, (collar ? radius : g.radius) * 2 * ratio)
            let ideal: CGFloat = switch traits.shape {
            case .portrait: max(86, width * 1.18)
            case .landscape: width * 0.7
            case .square: width
            case .oval, .shield, .irregular: width * 1.1
            }
            let unit = g.bounds.height / 100
            let height = min(room, traits.labelHeight.map { CGFloat($0) * unit } ?? ideal)
            let preferred = traits.labelTop.map { g.top + CGFloat($0) * unit } ?? (top + (room - height) / 2)
            let y = min(bottom - height, max(top, preferred))
            return CGRect(x: (g.width - width) / 2, y: y, width: width, height: height)
        }
    }
}
