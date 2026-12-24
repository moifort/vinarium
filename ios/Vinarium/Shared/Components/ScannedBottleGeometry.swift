import os
import SwiftUI

extension BottleArtwork.ScannedBottle {
    /// Only dimensions take part in the style key. The expensive row-by-row glass
    /// profile is built on a bitmap cache miss, never when measuring a rail card.
    struct Geometry: Hashable, Sendable {
        private let silhouette: Silhouette
        /// The real bottle this one is drawn from; nil for a silhouette without a measured
        /// model, such as a decanter or a flask.
        let contour: BottleContour?
        let radius: CGFloat
        let neck: CGFloat
        let top: CGFloat
        let shoulderStart: CGFloat
        let shoulderEnd: CGFloat

        var width: CGFloat { max(100, radius * 2 + 12) }
        var bounds: CGRect { CGRect(x: width / 2 - radius, y: top, width: radius * 2, height: 296 - top) }

        /// Values in the design's 300-unit coordinate system. Each observation
        /// can be absent, even when the shape itself is reliable.
        init(silhouette: Silhouette, proportions: Proportions, contour: BottleContour?) {
            self.silhouette = silhouette
            self.contour = contour
            if let contour {
                let mouth = contour.mouth, unit = (296 - mouth) / contour.height, percent = (296 - mouth) / 100
                let body = min(102, max(23, proportions.bodyWidth.map { $0 * percent / 2 } ?? contour.radius * unit))
                // A neck read on a photo is a few pixels wide: it stays near the real
                // bottle's, which is always 28 to 32 mm across.
                let real = body * contour.neck / contour.radius
                let throat = proportions.neckWidth.map { $0 * percent / 2 } ?? real
                let from = mouth + contour.shoulder.start * unit, to = mouth + contour.shoulder.end * unit
                func near(_ value: CGFloat?, _ model: CGFloat) -> CGFloat {
                    min(model + 18, max(model - 18, value.map { mouth + $0 * percent } ?? model))
                }
                top = mouth
                radius = body
                neck = min(real * 1.12, max(real * 0.9, throat))
                shoulderStart = near(proportions.shoulderStart, from)
                shoulderEnd = max(shoulderStart + min(20, to - from), near(proportions.shoulderEnd, to))
                return
            }
            let model: (radius: CGFloat, neck: CGFloat, top: CGFloat, start: CGFloat, end: CGFloat) = switch silhouette {
            case .bordeaux: (38, 10.5, 8, 84, 114)
            case .burgundy: (42, 10, 8, 69, 144)
            case .flute: (27, 8.5, 8, 90, 174)
            case .provence: (35, 9, 8, 70, 130)
            case .champagne: (45, 12, 8, 75, 156)
            case .clavelin: (50, 17, 7, 86, 145)
            case .alsace: (31, 9.5, 6, 105, 181)
            case .mosel: (29, 9, 6, 74, 166)
            case .taperedRose: (56, 15, 7, 103, 183)
            case .rhone: (40, 11, 8, 79, 136)
            case .prestige: (52, 13, 9, 70, 169)
            case .port: (45, 13, 14, 74, 115)
            case .antique: (48, 12, 14, 82, 142)
            case .round: (55, 16, 44, 80, 110)
            case .square: (65, 18, 44, 82, 106)
            case .decanter: (96, 22, 8, 88, 194)
            case .bourbon: (92, 23, 8, 105, 183)
            case .apothecary: (66, 22, 24, 78, 123)
            case .malt: (53, 14, 19, 104, 151)
            case .vodka: (36, 11, 5, 86, 110)
            case .rum: (73, 21, 22, 88, 148)
            case .tequila: (67, 15, 14, 119, 205)
            case .faceted: (69, 20, 22, 83, 117)
            case .stubby: (49, 15, 54, 91, 131)
            case .longneck: (39, 12, 20, 102, 143)
            case .belgian: (56, 20, 7, 48, 159)
            case .steinie: (52, 16, 17, 79, 133)
            case .swingTop: (45, 16, 6, 122, 171)
            case .trappist: (50, 15, 13, 81, 157)
            case .largeBeer: (43, 12, 7, 87, 152)
            }
            top = model.top
            let unit = (296 - model.top) / 100
            radius = min(102, max(23, proportions.bodyWidth.map { $0 * unit / 2 } ?? model.radius))
            neck = min(radius * 0.52, max(7, proportions.neckWidth.map { $0 * unit / 2 } ?? model.neck))
            let start = proportions.shoulderStart.map { model.top + $0 * unit } ?? model.start
            let end = proportions.shoulderEnd.map { model.top + $0 * unit } ?? model.end
            // A single visible landmark can move without reversing the shoulder.
            let low = model.top + 29
            let high: CGFloat = silhouette == .provence ? 153 : 207
            let limit = proportions.shoulderEnd == nil ? high : min(high, max(low + 14, end))
            shoulderStart = max(low, min(start, limit - 14))
            shoulderEnd = max(shoulderStart + 14, min(high, end))
        }

        var labelTop: CGFloat {
            switch silhouette {
            // On the round face of the flask, not under its widest point.
            case _ where contour == .basquaise: shoulderStart + 46
            // The paper of a waisted bottle sits on its bust, above the waist.
            case .provence where contour != nil: shoulderEnd - 6
            case .decanter: shoulderStart + 0.55 * (shoulderEnd - shoulderStart)
            case .bourbon: shoulderStart + 0.66 * (shoulderEnd - shoulderStart)
            case .provence: 197
            default: shoulderEnd + 2
            }
        }

        var labelBottom: CGFloat {
            switch silhouette {
            case _ where contour == .basquaise: shoulderEnd + 29
            case .provence where contour != nil: shoulderEnd + 74
            case .taperedRose: 248
            case .decanter: 253
            default: 275
            }
        }

        var labelRadius: CGFloat {
            let ratio: CGFloat = switch silhouette {
            case .decanter: 0.69
            case .provence: contour == nil ? 0.69 : 0.88
            case .port where contour != nil: 0.92
            case _ where contour == .basquaise: 0.72
            case .steinie where contour != nil, .apothecary where contour != nil, .rum where contour != nil: 0.99
            case .antique, .rum, .tequila: 0.81
            case .taperedRose, .prestige, .steinie, .apothecary: 0.9
            case .bourbon: 0.92
            case .swingTop: 0.95
            default: 0.99
            }
            return radius * ratio
        }

        private static let profileCache = OSAllocatedUnfairLock<[Geometry: BottleGlass.Profile]>(initialState: [:])

        var profile: BottleGlass.Profile {
            if let hit = Self.profileCache.withLock({ $0[self] }) { return hit }
            let computed = BottleGlass.Profile(path: outline, capsuleHeight: 55, curveSteps: contour == nil ? 24 : 6)
            Self.profileCache.withLock { cache in
                if cache.count >= 256 { cache.removeAll(keepingCapacity: true) }
                cache[self] = computed
            }
            return computed
        }

        /// Build one half in local coordinates then mirror its control points in
        /// reverse order. A single closed path keeps the glass free of a centre seam.
        private struct Segment {
            let end: CGPoint
            let controls: (CGPoint, CGPoint)?
        }

        private var outline: Path {
            if let contour {
                return contour.path(
                    x: width / 2, top: top, bottom: 296,
                    radius: radius, neck: neck, shoulder: (shoulderStart, shoulderEnd)
                )
            }
            let x = width / 2, r = radius, n = neck
            let a = shoulderStart, b = shoulderEnd, h = b - a
            var side = [Segment(end: CGPoint(x: n, y: top), controls: nil)]
            func line(_ u: CGFloat, _ v: CGFloat) {
                side.append(Segment(end: CGPoint(x: u, y: v), controls: nil))
            }
            func curve(_ u1: CGFloat, _ v1: CGFloat, _ u2: CGFloat, _ v2: CGFloat, _ u: CGFloat, _ v: CGFloat) {
                side.append(Segment(end: CGPoint(x: u, y: v), controls: (CGPoint(x: u1, y: v1), CGPoint(x: u2, y: v2))))
            }
            let mouth = silhouette == .swingTop ? n * 1.46 : n
            if silhouette == .swingTop {
                curve(n, top + 18, mouth, a - 25, mouth, a)
            } else {
                line(n, a)
            }
            switch silhouette {
            case .belgian, .trappist:
                let mid = n + (r - n) * (silhouette == .belgian ? 0.57 : 0.33)
                curve(n, a + h * 0.24, mid, a + h * 0.23, mid, a + h * 0.51)
                curve(mid, a + h * 0.66, r, a + h * 0.66, r, b)
            case .decanter, .bourbon, .rum:
                curve(n, a + h * 0.12, r, a + h * 0.15, r, b)
            case .square, .faceted, .vodka:
                line(n + (r - n) * 0.88, b - h * 0.28)
                curve(r - 1, b - h * 0.19, r, b - 2, r, b)
            case .flute, .alsace, .mosel, .prestige, .tequila, .champagne, .burgundy:
                let slope: CGFloat = silhouette == .mosel || silhouette == .tequila ? 0.68 : 0.46
                curve(n, a + h * slope, r, a + h * 0.73, r, b)
            case .port, .apothecary, .steinie:
                curve(n, a + h * 0.58, r, a + h * 0.14, r, b)
            default:
                curve(mouth, a + h * 0.35, r, a + h * 0.45, r, b)
            }
            var foot = r
            switch silhouette {
            case .decanter:
                curve(r, b + (294 - b) * 0.43, r * 0.77, 273, r * 0.59, 290)
                curve(r * 0.54, 295, r * 0.3, 296, 0, 296)
            case .provence:
                curve(r, 174, r * 0.42, 178, r, 232)
            case .swingTop:
                curve(r, b + 23, r * 0.92, 255, r, 273)
            case .antique, .tequila, .rum, .prestige, .steinie, .apothecary, .taperedRose:
                let taper: CGFloat = switch silhouette {
                case .antique, .tequila, .rum: 0.81
                default: 0.9
                }
                foot *= taper
                curve(r, b + 24, foot, 256, foot, 277)
            default:
                break
            }
            if silhouette != .decanter {
                let corner = min(foot * 0.26, silhouette == .bourbon ? 20 : 10)
                line(foot, 294 - corner)
                curve(foot, 294 - corner * 0.3, foot - corner * 0.3, 294, foot - corner, 294)
                curve(foot * 0.5, 295, foot * 0.3, 296, 0, 296)
            }
            func point(_ p: CGPoint, _ sign: CGFloat) -> CGPoint { CGPoint(x: x + sign * p.x, y: p.y) }
            return Path { path in
                path.move(to: CGPoint(x: x + n, y: top))
                for sign: CGFloat in [1, -1] {
                    for index in 1..<side.count {
                        let j = sign == 1 ? index : side.count - index
                        let end = point(side[sign == 1 ? j : j - 1].end, sign)
                        if let (u, v) = side[j].controls {
                            path.addCurve(to: end, control1: point(sign == 1 ? u : v, sign), control2: point(sign == 1 ? v : u, sign))
                        } else {
                            path.addLine(to: end)
                        }
                    }
                }
                path.closeSubpath()
            }
        }
    }
}

extension BottleContour {
    /// The real bottle a scan names, when its silhouette has a measured model.
    init?(observed silhouette: BottleArtwork.LabelTraits.Silhouette, type: BeverageType) {
        switch silhouette {
        case .bordeaux: self = .bordeaux
        case .burgundy, .rhone: self = .burgundy
        case .flute: self = type == .sake ? .sake : .flute
        case .alsace, .mosel: self = .flute
        case .champagne: self = .champagne
        case .provence: self = .provence
        case .clavelin: self = .clavelin
        case .port: self = .port
        case .longneck: self = .longneck
        case .belgian, .steinie: self = .steinie
        case .largeBeer: self = .largeBeer
        case .round: self = .cognac
        case .square: self = .square
        case .apothecary: self = .gin
        case .vodka: self = .vodka
        case .rum: self = .rum
        case .taperedRose, .prestige, .antique, .stubby, .decanter, .bourbon, .malt, .tequila, .faceted, .swingTop, .trappist:
            return nil
        }
    }

    /// The usual bottle of a drink that is not wine, the one its shipped template shows.
    init?(usualFor type: BeverageType, subtype: BeverageSubtype?) {
        switch type {
        case .wine: return nil
        case .beer:
            self = switch subtype {
            case .amber, .stout: .ale
            case .brune, .blanche: .steinie
            case .triple: .largeBeer
            default: .longneck
            }
        case .spirit:
            self = switch subtype {
            case .whisky: .whisky
            case .cognac: .cognac
            case .armagnac: .basquaise
            case .rum: .rum
            case .gin: .gin
            case .tequila: .square
            case .vodka: .vodka
            case .liqueur: .liqueur
            case .eauDeVie: .flute
            default: .digestif
            }
        case .cider: self = .champagne
        case .sake: self = .sake
        case .other: self = .bordeaux
        }
    }
}
