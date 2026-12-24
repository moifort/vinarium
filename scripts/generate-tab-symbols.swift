// Generates the custom SF Symbol templates (Accueil, Cave, Alcools, Scanner and Add tabs, and the
// bottles of the add sheet) into
// ios/Vinarium/Assets.xcassets/<name>.symbolset/.
// Run from the repo root: swift scripts/generate-tab-symbols.swift
//
// Glyphs are drawn in SVG coordinate space (y down), centered on (0,0), in a
// 380-unit-tall design box. The symbol renderer only fills paths (stroke
// styles are ignored), so stroked geometry is expanded to filled outlines with
// CGPath.copy(strokingWithWidth:). Knockouts are resolved into clean filled
// paths with CGPath.subtracting(_:) so every weight renders without masks or
// overlapping strokes.

import AppKit

let assets = FileManager.default.currentDirectoryPath + "/ios/Vinarium/Assets.xcassets"
let centers: [(name: String, x: CGFloat)] = [
  ("Ultralight", 559.219), ("Regular", 1575.99), ("Black", 2592.28),
]
let cy: CGFloat = 892
let strokes: [String: CGFloat] = ["Ultralight": 8, "Regular": 18, "Black": 34]

// MARK: - Path helpers (SVG coordinate space, y down, glyphs centered on 0,0)

let k: CGFloat = 0.5522847498 // cubic approximation of a quarter circle

func bottlePath(
  sx: CGFloat,
  sy: CGFloat,
  dx: CGFloat = 0,
  dy: CGFloat = 0,
  neckCorner: CGFloat = 0
) -> CGPath {
  let p = CGMutablePath()
  func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx + dx, y: y * sy + dy) }
  if neckCorner > 0 {
    p.move(to: pt(-28 + neckCorner, -190))
    p.addQuadCurve(to: pt(-28, -190 + neckCorner), control: pt(-28, -190))
  } else {
    p.move(to: pt(-28, -190))
  }
  p.addLine(to: pt(-28, -75))
  p.addCurve(to: pt(-70, -5), control1: pt(-28, -45), control2: pt(-70, -38))
  p.addLine(to: pt(-70, 166))
  p.addQuadCurve(to: pt(-46, 190), control: pt(-70, 190))
  p.addLine(to: pt(46, 190))
  p.addQuadCurve(to: pt(70, 166), control: pt(70, 190))
  p.addLine(to: pt(70, -5))
  p.addCurve(to: pt(28, -75), control1: pt(70, -38), control2: pt(28, -45))
  if neckCorner > 0 {
    p.addLine(to: pt(28, -190 + neckCorner))
    p.addQuadCurve(to: pt(28 - neckCorner, -190), control: pt(28, -190))
  } else {
    p.addLine(to: pt(28, -190))
  }
  p.closeSubpath()
  return p
}

/// Rounded cross centered at (cx, cy), unioned into a single closed contour so
/// there is no internal overlap at the intersection.
func plusPath(cx: CGFloat, cy: CGFloat, arm: CGFloat, thickness: CGFloat) -> CGPath {
  let h = CGMutablePath()
  h.move(to: CGPoint(x: cx - arm, y: cy))
  h.addLine(to: CGPoint(x: cx + arm, y: cy))
  let v = CGMutablePath()
  v.move(to: CGPoint(x: cx, y: cy - arm))
  v.addLine(to: CGPoint(x: cx, y: cy + arm))
  let hs = h.copy(strokingWithWidth: thickness, lineCap: .round, lineJoin: .round, miterLimit: 10)
  let vs = v.copy(strokingWithWidth: thickness, lineCap: .round, lineJoin: .round, miterLimit: 10)
  return hs.union(vs)
}

/// Expands a closed silhouette outward by `gap` so it can cleanly knock out an
/// overlapping layer behind it (Apple SF Symbols badge/depth separation).
func expandedHalo(_ path: CGPath, gap: CGFloat) -> CGPath {
  let ring = path.copy(strokingWithWidth: gap * 2, lineCap: .round, lineJoin: .round, miterLimit: 10)
  return path.union(ring)
}

func viewfinderCorners() -> [CGPath] {
  // Quarter-circle corners of radius 40, arms 80 long, at the 380 box corners.
  let c = 40 * k
  func corner(_ sx: CGFloat, _ sy: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: sx * 110, y: sy * 190))
    p.addLine(to: CGPoint(x: sx * 150, y: sy * 190))
    p.addCurve(
      to: CGPoint(x: sx * 190, y: sy * 150),
      control1: CGPoint(x: sx * (150 + c), y: sy * 190),
      control2: CGPoint(x: sx * 190, y: sy * (150 + c)))
    p.addLine(to: CGPoint(x: sx * 190, y: sy * 110))
    return p
  }
  return [corner(-1, -1), corner(1, -1), corner(-1, 1), corner(1, 1)]
}

func burgundyBottlePath(
  sx: CGFloat,
  sy: CGFloat,
  dx: CGFloat = 0,
  dy: CGFloat = 0,
  neckCorner: CGFloat = 7
) -> CGPath {
  let p = CGMutablePath()
  func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx + dx, y: y * sy + dy) }
  p.move(to: pt(-26 + neckCorner, -170))
  p.addQuadCurve(to: pt(-26, -170 + neckCorner), control: pt(-26, -170))
  p.addLine(to: pt(-26, -110))
  p.addCurve(to: pt(-81, 30), control1: pt(-26, -56), control2: pt(-81, -28))
  p.addLine(to: pt(-81, 134))
  p.addQuadCurve(to: pt(-53, 162), control: pt(-81, 162))
  p.addLine(to: pt(53, 162))
  p.addQuadCurve(to: pt(81, 134), control: pt(81, 162))
  p.addLine(to: pt(81, 30))
  p.addCurve(to: pt(26, -110), control1: pt(81, -28), control2: pt(26, -56))
  p.addLine(to: pt(26, -170 + neckCorner))
  p.addQuadCurve(to: pt(26 - neckCorner, -170), control: pt(26, -170))
  p.closeSubpath()
  return p
}

/// Accueil (`tab.home.fill`): detached SF chevron roof with a clean depth
/// cutout above a soft rounded house body and vaulted cellar-arch doorway.
func homeElements(for weight: String) -> [Element] {
  let (roofStroke, haloGap, archRadius): (CGFloat, CGFloat, CGFloat) =
    switch weight {
    case "Ultralight": (24, 22, 48)
    case "Black": (58, 23, 38)
    default: (44, 22, 44)
    }

  let roofCenterline = CGMutablePath()
  roofCenterline.move(to: CGPoint(x: -166, y: -18))
  roofCenterline.addLine(to: CGPoint(x: 0, y: -162))
  roofCenterline.addLine(to: CGPoint(x: 166, y: -18))

  let roofFilled = roofCenterline.copy(
    strokingWithWidth: roofStroke, lineCap: .round, lineJoin: .round, miterLimit: 10)
  let roofHalo = roofCenterline.copy(
    strokingWithWidth: roofStroke + haloGap * 2, lineCap: .round, lineJoin: .round, miterLimit: 10)

  let body = CGMutablePath()
  body.move(to: CGPoint(x: 0, y: -124))
  body.addLine(to: CGPoint(x: 130, y: -12))
  body.addLine(to: CGPoint(x: 130, y: 130))
  body.addQuadCurve(to: CGPoint(x: 94, y: 166), control: CGPoint(x: 130, y: 166))
  body.addLine(to: CGPoint(x: -94, y: 166))
  body.addQuadCurve(to: CGPoint(x: -130, y: 130), control: CGPoint(x: -130, y: 166))
  body.addLine(to: CGPoint(x: -130, y: -12))
  body.closeSubpath()

  let archY: CGFloat = 76
  let r = archRadius
  let arch = CGMutablePath()
  arch.move(to: CGPoint(x: -r, y: 174))
  arch.addLine(to: CGPoint(x: -r, y: archY))
  arch.addCurve(
    to: CGPoint(x: 0, y: archY - r),
    control1: CGPoint(x: -r, y: archY - r * k),
    control2: CGPoint(x: -r * k, y: archY - r))
  arch.addCurve(
    to: CGPoint(x: r, y: archY),
    control1: CGPoint(x: r * k, y: archY - r),
    control2: CGPoint(x: r, y: archY - r * k))
  arch.addLine(to: CGPoint(x: r, y: 174))
  arch.closeSubpath()

  let bodyTrimmed = body.subtracting(roofHalo).subtracting(arch)
  return [
    .filled(bodyTrimmed, evenOdd: false),
    .filled(roofFilled, evenOdd: false),
  ]
}

/// Cave (`tab.cellar.fill`): tall rounded 2×3 wine cabinet ("Armoire 2×3") with
/// two horizontal shelf dividers and six solid bottle-end circles.
func cellarElements(for weight: String) -> [Element] {
  let (frameStroke, shelfStroke, circleR): (CGFloat, CGFloat, CGFloat) =
    switch weight {
    case "Ultralight": (16, 13, 23)
    case "Black": (40, 28, 25)
    default: (32, 22, 26)
    }

  let frameCenter = CGPath(
    roundedRect: CGRect(x: -116, y: -156, width: 232, height: 312),
    cornerWidth: 42, cornerHeight: 42, transform: nil)
  let frameFilled = frameCenter.copy(
    strokingWithWidth: frameStroke, lineCap: .round, lineJoin: .round, miterLimit: 10)

  let shelf1 = CGMutablePath()
  shelf1.move(to: CGPoint(x: -116, y: -50))
  shelf1.addLine(to: CGPoint(x: 116, y: -50))
  let shelf1Filled = shelf1.copy(
    strokingWithWidth: shelfStroke, lineCap: .butt, lineJoin: .miter, miterLimit: 10)

  let shelf2 = CGMutablePath()
  shelf2.move(to: CGPoint(x: -116, y: 50))
  shelf2.addLine(to: CGPoint(x: 116, y: 50))
  let shelf2Filled = shelf2.copy(
    strokingWithWidth: shelfStroke, lineCap: .butt, lineJoin: .miter, miterLimit: 10)

  let cabinet = frameFilled.union(shelf1Filled).union(shelf2Filled)

  var elements: [Element] = [.filled(cabinet, evenOdd: false)]
  for cy in [-100.0, 0.0, 100.0] {
    for cx in [-43.0, 43.0] {
      let circle = CGPath(
        ellipseIn: CGRect(x: cx - circleR, y: cy - circleR, width: circleR * 2, height: circleR * 2),
        transform: nil)
      elements.append(.filled(circle, evenOdd: false))
    }
  }
  return elements
}

/// Several bottles (`tab.wines.fill`): contrasting Burgundy and Bordeaux bottle duo with a
/// clean SF depth cutout and a negative-space wine label on the front bottle.
func winesElements(for weight: String) -> [Element] {
  let (widthScale, bottleGap, labelWidth, labelHeight): (CGFloat, CGFloat, CGFloat, CGFloat) =
    switch weight {
    case "Ultralight": (0.93, 21, 90, 110)
    case "Black": (1.06, 24, 82, 100)
    default: (1.00, 22, 88, 106)
    }

  let backBurgundy = burgundyBottlePath(
    sx: 1.00 * widthScale, sy: 1.00, dx: -57, dy: 14, neckCorner: 7)
  let frontBordeaux = bottlePath(
    sx: 1.01 * widthScale, sy: 0.97, dx: 45, dy: 0, neckCorner: 7)

  let labelRect = CGRect(
    x: 45 - labelWidth / 2,
    y: 59 - labelHeight / 2,
    width: labelWidth,
    height: labelHeight)
  let labelCutout = CGPath(
    roundedRect: labelRect, cornerWidth: 14, cornerHeight: 14, transform: nil)

  let frontHalo = expandedHalo(frontBordeaux, gap: bottleGap)
  let backTrimmed = backBurgundy.subtracting(frontHalo)
  let frontLabeled = frontBordeaux.subtracting(labelCutout)

  return [
    .filled(backTrimmed, evenOdd: false),
    .filled(frontLabeled, evenOdd: false),
  ]
}

/// Alcools (`tab.drinks.fill`): a labelled wine bottle in front of a whisky and a beer,
/// their caps detached and level with the glass of their necks. Drawn in a 48 x 52 box.
func drinksElements(for weight: String) -> [Element] {
  let (gap, labelInset): (CGFloat, CGFloat) =
    switch weight {
    case "Ultralight": (2.5, -0.3)
    case "Black": (2.6, 0.6)
    default: (2.5, 0)
    }
  let unit: CGFloat = 380 / 52

  /// A bottle standing on y 50.5, symmetric around `x`: half widths of its neck and body,
  /// the heights where the neck starts, the shoulders start and the body starts.
  func bottle(
    x: CGFloat, neck: CGFloat, body: CGFloat, top: CGFloat, shoulder: CGFloat, bodyTop: CGFloat, curve: CGFloat
  ) -> CGMutablePath {
    let p = CGMutablePath()
    func pt(_ dx: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (x + dx - 24) * unit, y: (y - 26) * unit) }
    p.move(to: pt(-neck, top))
    p.addLine(to: pt(neck, top))
    p.addLine(to: pt(neck, shoulder))
    p.addCurve(
      to: pt(body, bodyTop), control1: pt(neck, shoulder + curve), control2: pt(body, bodyTop - (bodyTop - shoulder) * 0.55))
    p.addLine(to: pt(body, 47.5))
    p.addQuadCurve(to: pt(body - 3, 50.5), control: pt(body, 50.5))
    p.addLine(to: pt(-body + 3, 50.5))
    p.addQuadCurve(to: pt(-body, 47.5), control: pt(-body, 50.5))
    p.addLine(to: pt(-body, bodyTop))
    p.addCurve(
      to: pt(-neck, shoulder), control1: pt(-body, bodyTop - (bodyTop - shoulder) * 0.55), control2: pt(-neck, shoulder + curve))
    p.closeSubpath()
    return p
  }
  func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGPath {
    CGPath(rect: CGRect(x: (x - 24) * unit, y: (y - 26) * unit, width: width * unit, height: height * unit), transform: nil)
  }

  let wine = bottle(x: 25, neck: 2.7, body: 8.2, top: 2, shoulder: 15.5, bodyTop: 27, curve: 4)
  let whisky = bottle(x: 12, neck: 3.2, body: 9.5, top: 11, shoulder: 16.5, bodyTop: 24, curve: 2)
    .union(box(8.8, 6, 6.4, 3.2))
  let beer = bottle(x: 38, neck: 2.3, body: 7.2, top: 16.5, shoulder: 22.5, bodyTop: 34, curve: 4.5)
    .union(box(35.7, 12.2, 4.6, 2.6))
  let halo = expandedHalo(wine, gap: gap * unit)
  let label = box(20 + labelInset, 30 + labelInset, 10 - labelInset * 2, 11 - labelInset * 2)
  return [
    .filled(whisky.subtracting(halo), evenOdd: false),
    .filled(beer.subtracting(halo), evenOdd: false),
    .filled(wine.subtracting(label), evenOdd: false),
  ]
}

/// One bottle (`bottle.fill`): the labelled front bottle of `tab.wines.fill`
/// alone, centered, so the two read as one and several side by side.
func bottleElements(for weight: String) -> [Element] {
  let (widthScale, labelWidth, labelHeight): (CGFloat, CGFloat, CGFloat) =
    switch weight {
    case "Ultralight": (0.93, 90, 110)
    case "Black": (1.06, 82, 100)
    default: (1.00, 88, 106)
    }

  let bottle = bottlePath(sx: 1.01 * widthScale, sy: 0.97, neckCorner: 7)
  let labelCutout = CGPath(
    roundedRect: CGRect(
      x: -labelWidth / 2, y: 59 - labelHeight / 2, width: labelWidth, height: labelHeight),
    cornerWidth: 14, cornerHeight: 14, transform: nil)
  return [.filled(bottle.subtracting(labelCutout), evenOdd: false)]
}

/// Option 2 (`tab.add.fill`): staggered pair of Bordeaux bottles with a clean
/// depth cutout between them and a knocked-out SF `+` badge in the lower right.
func addBottlesElements(for weight: String) -> [Element] {
  let (bottleWidthScale, plusStroke, plusGap, bottleGap): (CGFloat, CGFloat, CGFloat, CGFloat) =
    switch weight {
    case "Ultralight": (0.93, 20, 24, 21)
    case "Black": (1.06, 54, 26, 23)
    default: (1.00, 38, 25, 22)
    }

  let backBottle = bottlePath(
    sx: 0.80 * bottleWidthScale, sy: 0.86, dx: -102, dy: 18, neckCorner: 7)
  let frontBottle = bottlePath(
    sx: 0.95 * bottleWidthScale, sy: 1.00, dx: -18, dy: 0, neckCorner: 7)

  let plusArm: CGFloat = weight == "Black" ? 60 : 62
  let plus = plusPath(cx: 90, cy: 104, arm: plusArm, thickness: plusStroke)
  let plusHalo = plusPath(cx: 90, cy: 104, arm: plusArm, thickness: plusStroke + plusGap * 2)

  let frontHalo = expandedHalo(frontBottle, gap: bottleGap)
  let backTrimmed = backBottle.subtracting(frontHalo)
  let frontTrimmed = frontBottle.subtracting(plusHalo)

  return [
    .filled(backTrimmed, evenOdd: false),
    .filled(frontTrimmed, evenOdd: false),
    .filled(plus, evenOdd: false),
  ]
}

// MARK: - Glyph definitions

enum Element {
  case stroked(CGPath) // expanded to a filled outline at the weight's width
  case filled(CGPath, evenOdd: Bool)
}

struct Glyph {
  let name: String
  let halfWidth: CGFloat
  let elementsForWeight: (String) -> [Element]
  /// Extra per-glyph scale on top of glyphScale. The trailing detached tab
  /// circle renders slightly smaller than regular tabs, so symbols living
  /// inside it get a tailored optical boost.
  var extraScale: CGFloat = 1
}

let glyphs: [Glyph] = [
  Glyph(
    name: "tab.home.fill", halfWidth: 188,
    elementsForWeight: homeElements(for:)),
  Glyph(
    name: "tab.cellar.fill", halfWidth: 138,
    elementsForWeight: cellarElements(for:)),
  Glyph(
    name: "tab.wines.fill", halfWidth: 145,
    elementsForWeight: winesElements(for:)),
  Glyph(
    name: "tab.drinks.fill", halfWidth: 162,
    elementsForWeight: drinksElements(for:)),
  Glyph(
    name: "bottle.fill", halfWidth: 78,
    elementsForWeight: bottleElements(for:)),
  Glyph(
    name: "tab.scan.fill", halfWidth: 197,
    elementsForWeight: { _ in
      viewfinderCorners().map { .stroked($0) }
        + [.filled(bottlePath(sx: 0.66, sy: 0.66), evenOdd: false)]
    },
    extraScale: 1.44),
  Glyph(
    name: "tab.add.fill", halfWidth: 175,
    elementsForWeight: addBottlesElements(for:),
    extraScale: 1.24),
]

// MARK: - SVG emission

func svgPathData(_ path: CGPath) -> String {
  var d = ""
  func f(_ v: CGFloat) -> String { String(format: "%.2f", v) }
  path.applyWithBlock { elem in
    let e = elem.pointee
    switch e.type {
    case .moveToPoint:
      d += "M \(f(e.points[0].x)),\(f(e.points[0].y)) "
    case .addLineToPoint:
      d += "L \(f(e.points[0].x)),\(f(e.points[0].y)) "
    case .addQuadCurveToPoint:
      d += "Q \(f(e.points[0].x)),\(f(e.points[0].y)) \(f(e.points[1].x)),\(f(e.points[1].y)) "
    case .addCurveToPoint:
      d += "C \(f(e.points[0].x)),\(f(e.points[0].y)) \(f(e.points[1].x)),\(f(e.points[1].y)) \(f(e.points[2].x)),\(f(e.points[2].y)) "
    case .closeSubpath:
      d += "Z "
    @unknown default:
      break
    }
  }
  return d.trimmingCharacters(in: .whitespaces)
}

/// System symbols overshoot the capline-baseline band by a wide margin; glyphs
/// drawn inside the 380-unit design box render visibly smaller than their
/// system neighbors (measured: house is 142x120 pt at a 100 pt configuration
/// where a band-fitting glyph is 75x85). Scaling the geometry, but not the
/// stroke widths, matches the system symbols' optical size and line weight.
let glyphScale: CGFloat = 1.70

func variantBody(_ g: Glyph, weight: String, strokeWidth: CGFloat) -> String {
  let total = glyphScale * g.extraScale
  var scale = CGAffineTransform(scaleX: total, y: total)
  return g.elementsForWeight(weight).map { element in
    switch element {
    case .stroked(let path):
      let outlined = path.copy(using: &scale)!.copy(
        strokingWithWidth: strokeWidth * total, lineCap: .round, lineJoin: .round, miterLimit: 10)
      return "   <path d=\"\(svgPathData(outlined))\" style=\"fill:black;stroke:none;\"/>"
    case .filled(let path, let evenOdd):
      let rule = evenOdd ? " fill-rule=\"evenodd\"" : ""
      return "   <path\(rule) d=\"\(svgPathData(path.copy(using: &scale)!))\" style=\"fill:black;stroke:none;\"/>"
    }
  }.joined(separator: "\n")
}

func template(_ g: Glyph) -> String {
  let variants = centers.map { center in
    """
      <g id="\(center.name)-M" transform="matrix(1 0 0 1 \(center.x) \(cy))">
    \(variantBody(g, weight: center.name, strokeWidth: strokes[center.name]!))
      </g>
    """
  }.joined(separator: "\n")
  let left = String(format: "%.2f", centers[1].x - g.halfWidth * glyphScale * g.extraScale)
  let right = String(format: "%.2f", centers[1].x + g.halfWidth * glyphScale * g.extraScale)
  return """
    <?xml version="1.0" encoding="UTF-8"?>
    <svg version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="3300" height="2200">
     <!--glyph: "\(g.name)", point size: 100.0, template writer version: "8"-->
     <g id="Notes">
      <rect height="2200" id="artboard" style="fill:white;opacity:1" width="3300" x="0" y="0"/>
      <line id="" style="fill:none;stroke:black;opacity:0.5;stroke-width:0.5;" x1="263" x2="3036" y1="292" y2="292"/>
      <text id="template-version" style="stroke:none;fill:black;font-family:sans-serif;font-size:13px;font-weight:bold;" transform="matrix(1 0 0 1 263 322)">Template v.3.0</text>
      <text id="descriptive-name" style="stroke:none;fill:black;font-family:sans-serif;font-size:13px;" transform="matrix(1 0 0 1 263 1953)">\(g.name)</text>
      <text style="stroke:none;fill:black;font-family:sans-serif;font-size:13px;" transform="matrix(1 0 0 1 559.219 1993)">Ultralight</text>
      <text style="stroke:none;fill:black;font-family:sans-serif;font-size:13px;" transform="matrix(1 0 0 1 1575.99 1993)">Regular</text>
      <text style="stroke:none;fill:black;font-family:sans-serif;font-size:13px;" transform="matrix(1 0 0 1 2592.28 1993)">Black</text>
     </g>
     <g id="Guides">
      <line id="Capline-S" style="fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;" x1="263" x2="3036" y1="696" y2="696"/>
      <line id="Baseline-S" style="fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;" x1="263" x2="3036" y1="1088" y2="1088"/>
      <line id="Capline-M" style="fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;" x1="263" x2="3036" y1="696" y2="696"/>
      <line id="Baseline-M" style="fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;" x1="263" x2="3036" y1="1088" y2="1088"/>
      <line id="Capline-L" style="fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;" x1="263" x2="3036" y1="696" y2="696"/>
      <line id="Baseline-L" style="fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;" x1="263" x2="3036" y1="1088" y2="1088"/>
      <line id="left-margin" style="fill:none;stroke:#00AEEF;stroke-width:0.5;" x1="\(left)" x2="\(left)" y1="600.785" y2="1183.21"/>
      <line id="right-margin" style="fill:none;stroke:#00AEEF;stroke-width:0.5;" x1="\(right)" x2="\(right)" y1="600.785" y2="1183.21"/>
     </g>
     <g id="Symbols">
    \(variants)
     </g>
    </svg>

    """
}

for g in glyphs {
  let dir = "\(assets)/\(g.name).symbolset"
  try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
  try template(g).write(toFile: "\(dir)/\(g.name).svg", atomically: true, encoding: .utf8)
  let contents = """
    {
      "info" : {
        "author" : "xcode",
        "version" : 1
      },
      "symbols" : [
        {
          "filename" : "\(g.name).svg",
          "idiom" : "universal"
        }
      ]
    }

    """
  try contents.write(toFile: "\(dir)/Contents.json", atomically: true, encoding: .utf8)
  print("wrote \(g.name)")
}
