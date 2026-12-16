import Foundation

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
