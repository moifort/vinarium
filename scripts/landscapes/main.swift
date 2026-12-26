import Foundation
import ImageIO

// Cases for VineyardAtlas (the main file of the check), compiled with it by scripts/check-landscapes.sh:
// which landscape a wine's origin gives, and that every alias of the catalogue
// finds its own picture. Exits non-zero on the first wrong case.

let path = CommandLine.arguments.dropFirst().first ?? "ios/Vinarium/Resources/Landscapes/landscapes.json"
let atlas = try VineyardAtlas(data: Data(contentsOf: URL(fileURLWithPath: path)))

// (country, appellation, region, expected landscape)
let cases: [(String, String, String, String)] = [
    // Astra's targeted cases.
    ("FR", "Pouilly-Fumé AOP", "Loire", "fr-pouilly"), ("FR", "Pouilly Fuisse", "Bourgogne", "fr-maconnais"),
    ("FR", "AOC CÔTE-RÔTIE", "Rhône", "fr-rhone-nord"), ("FR", "Châteauneuf-du-Pape", "Rhône", "fr-rhone-sud"),
    ("FR", "Montrachet", "Bourgogne", "fr-beaune"), ("FR", "Pomerol", "Bordeaux", "fr-pomerol"),
    ("FR", "", "Bordeaux", "fr-bordelais"), ("FR", "Cassis", "Provence", "fr-bandol"),
    ("FR", "Sauternes", "Bordeaux", "fr-sauternes"), ("PT", "Porto", "", "pt-douro"),
    ("US", "Oakville", "California", "us-napa"), ("AR", "Valle de Uco", "", "ar-mendoza"),
    ("IT", "Barolo DOCG", "Piemonte", "it-langhe"), ("DE", "Mosel", "", "de-mosel"),
    ("JP", "", "山梨県", "jp-yamanashi"), ("NZ", "", "Marlborough", "nz-marlborough"),
    ("ES", "Cava", "", "neutre"), ("IT", "Montepulciano", "", "neutre"), ("FR", "Napa", "Bordeaux", "neutre"),
    ("", "Merlot", "", "neutre"), ("", "Malbec", "", "neutre"), ("", "", "", "neutre"),
    ("US", "", "California", "neutre"), ("FR", "Porto Vecchio", "Corse", "fr-corse-sud"),
    ("IT", "Etna Rosso", "Sicilia", "it-etna"), ("ES", "Rioja Reserva", "", "es-rioja"),
    ("US", "Willamette Valley", "Oregon", "us-willamette"), ("CH", "Dézaley", "Vaud", "ch-lavaux"),
    ("FR", "Moulin-à-Vent", "", "fr-beaujolais"), ("ZA", "Stellenbosch", "", "za-stellenbosch"),
    ("AU", "Barossa Valley", "", "au-barossa"), ("IT", "Chianti Classico", "Toscana", "it-chianti"),
    ("AR", "Mendoza", "", "ar-mendoza"), ("CA", "Niagara Peninsula", "Ontario", "ca-niagara"),
    // Nested names: the whole, most specific name wins.
    ("FR", "Porto-Vecchio", "", "fr-corse-sud"), ("", "Porto-Vecchio", "", "fr-corse-sud"),
    ("PT", "Vinho do Porto", "", "pt-douro"), ("FR", "Pouilly-sur-Loire", "Loire", "fr-pouilly"),
    ("FR", "Muscat du Cap Corse", "", "fr-corse"),
    // The country as names, codes and other languages.
    ("France", "Margaux", "Bordeaux", "fr-medoc"), ("フランス", "Margaux", "", "fr-medoc"),
    ("Francia", "Margaux", "", "fr-medoc"), ("FRA", "Margaux", "", "fr-medoc"),
    ("Deutschland", "Mosel", "", "de-mosel"), ("ドイツ", "", "Mosel", "de-mosel"),
    ("Allemagne", "", "Mosel", "de-mosel"), ("États-Unis", "Oakville", "", "us-napa"),
    ("USA", "", "Willamette Valley", "us-willamette"), ("日本", "", "山梨県", "jp-yamanashi"),
    ("España", "Rioja", "", "es-rioja"), ("Portugal", "Douro", "", "pt-douro"),
    ("Italia", "Barolo", "", "it-langhe"), ("Italie", "Etna DOC", "", "it-etna"),
    // A country that disagrees, or that is not one, gives the neutral vineyard.
    ("Italie", "Margaux", "", "neutre"), ("Atlantis", "Margaux", "", "neutre"),
    ("ES", "", "Bordeaux", "neutre"),
    // Mentions and words around the place.
    ("", "Saint-Émilion Grand Cru", "", "fr-saint-emilion"), ("", "", "Vallée de la Loire", "fr-loire"),
    ("", "Côtes du Rhône Villages AOC", "", "fr-rhone"),
    // Nothing that places a bottle.
    ("", "Cabernet Sauvignon", "", "neutre"), ("", "Rosé", "", "neutre"), ("", "", "Vin de France", "neutre"),
]

var failures = 0
for (country, appellation, region, expected) in cases {
    let got = atlas.landscape(country: country, appellation: appellation, region: region).id
    if got != expected {
        print("✗ \(country) / \(appellation) / \(region): \(got), expected \(expected)")
        failures += 1
    }
}
var aliases = 0
for entry in atlas.entries {
    for alias in entry.aliases {
        aliases += 1
        let got = atlas.landscape(country: entry.country, appellation: alias, region: nil).id
        if got != entry.id {
            print("✗ alias \(alias) (\(entry.country)): \(got), expected \(entry.id)")
            failures += 1
        }
    }
}
if failures > 0 { print("\(failures) wrong"); exit(1) }
print("\(cases.count) cases and \(aliases) aliases of \(atlas.entries.count) landscapes match.")

// Every selectable style must have artwork; a missing or mismatched subtype
// must use the right family's default without affecting wine's origin matcher.
let resources = URL(fileURLWithPath: path).deletingLastPathComponent().deletingLastPathComponent()
let folder = resources.appendingPathComponent("BeverageArtwork")
let artwork = try JSONDecoder().decode(
    BeverageArtwork.self, from: Data(contentsOf: folder.appendingPathComponent("beverage-artwork.json"))
)
var keys: Set<String> = []
for type in [BeverageType.beer, .spirit] {
    for subtype in BeverageSubtype.allowed(for: type) {
        let key = BeverageArtwork.key(for: type, subtype: subtype)
        precondition(key == "\(type.rawValue)-\(subtype.rawValue)", "Wrong artwork for \(type) / \(subtype)")
        keys.insert(key)
    }
    for subtype in [nil, .other, .junmai] as [BeverageSubtype?] {
        precondition(BeverageArtwork.key(for: type, subtype: subtype) == "\(type.rawValue)-other")
        precondition(type.kindLabel(subtype) == type.label)
    }
}
for type in [BeverageType.cider, .sake, .other] {
    for subtype in BeverageSubtype.allowed(for: type) {
        precondition(BeverageArtwork.key(for: type, subtype: subtype) == type.rawValue)
    }
    keys.insert(type.rawValue)
}
precondition(keys == Set(artwork.bottles.keys), "Unexpected or missing bottle templates")
precondition(keys == Set(artwork.landscapes.keys), "Unexpected or missing landscapes")
for (key, bottle) in artwork.bottles {
    // A bottle names its photograph without an extension, as the app's loader asks for it.
    precondition(bottle.file == "bottle-\(key)")
    let paper = bottle.paper, name = bottle.name, kind = bottle.kind
    precondition(bottle.glassWidth <= 160 && paper.width > 0 && paper.width <= bottle.glassWidth)
    precondition(bottle.top > 0 && bottle.top < paper.top && paper.height > 0 && paper.top + paper.height <= 300)
    // Shares of the paper's height: the name in its room, the kind under it.
    precondition(name.from > 0 && name.from < name.to && name.to < kind.y && kind.y < 1)
    precondition(name.size > 0 && kind.size > 0 && name.width > 0 && name.width <= 1)
}
let files = Set(artwork.bottles.values.map { "\($0.file).webp" } + artwork.landscapes.values.map(\.file))
let inAtlas = Set(atlas.entries.map(\.file))
// The headers and type cards of the drinks tab live beside them, outside the catalogue.
let bundled = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    .filter { $0.hasSuffix(".webp") && !$0.hasPrefix("header-") && !$0.hasPrefix("type-") }
precondition(files.subtracting(inAtlas) == Set(bundled), "Unreferenced or missing asset")
for file in bundled {
    let url = folder.appendingPathComponent(file)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { fatalError("Cannot decode \(file)") }
    if file.hasPrefix("bottle-") {
        precondition(image.width == 480 && image.height == 900, "Wrong template size for \(file)")
        precondition([.premultipliedLast, .premultipliedFirst, .first, .last].contains(image.alphaInfo), "Opaque \(file)")
    } else {
        precondition(image.width == 1206 && image.height == 1206, "Wrong landscape size for \(file)")
    }
}
print("\(artwork.bottles.count) bottle templates and \(artwork.landscapes.count) beverage landscapes match.")
