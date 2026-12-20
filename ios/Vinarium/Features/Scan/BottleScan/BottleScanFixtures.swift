import CoreGraphics
import Foundation

extension ScanResult {
    /// A label read on a shelf: the fields a checklist row shows.
    static func shelfLabel(
        name: String,
        domain: String?,
        vintage: Int?,
        appellation: String?,
        color: WineColor?,
        recognized: Bool = true
    ) -> ScanResult {
        ScanResult(
            recognized: recognized,
            name: name,
            beverageType: .wine,
            domain: domain,
            vintage: vintage,
            appellation: appellation,
            cuvee: nil,
            region: nil,
            country: "France",
            color: color,
            subtype: nil,
            grapeVarieties: [],
            alcoholContent: nil,
            classification: nil,
            drinkFrom: nil,
            drinkUntil: nil,
            estimatedPrice: nil
        )
    }
}

extension DetectedWine {
    /// A shelf of five wines, one of them already in the cellar and one unreadable.
    static let shelf: [DetectedWine] = [
        DetectedWine(
            id: 0,
            label: .shelfLabel(
                name: "Les Pierrelles", domain: "Domaine Belle", vintage: 2020,
                appellation: "Crozes-Hermitage", color: .red
            ),
            count: 3,
            boxes: [
                CGRect(x: 0.02, y: 0.1, width: 0.12, height: 0.8),
                CGRect(x: 0.15, y: 0.1, width: 0.12, height: 0.8),
                CGRect(x: 0.28, y: 0.1, width: 0.12, height: 0.8),
            ],
            inCellar: 2
        ),
        DetectedWine(
            id: 1,
            label: .shelfLabel(
                name: "Clos des Mouches", domain: "Joseph Drouhin", vintage: 2019,
                appellation: "Beaune Premier Cru", color: .white
            ),
            count: 2,
            boxes: [
                CGRect(x: 0.42, y: 0.1, width: 0.12, height: 0.8),
                CGRect(x: 0.55, y: 0.1, width: 0.12, height: 0.8),
            ],
            inCellar: 0
        ),
        DetectedWine(
            id: 2,
            label: .shelfLabel(
                name: "Whispering Angel", domain: "Château d'Esclans", vintage: 2023,
                appellation: "Côtes de Provence", color: .rosé
            ),
            count: 1,
            boxes: [CGRect(x: 0.68, y: 0.1, width: 0.1, height: 0.8)],
            inCellar: 0
        ),
        DetectedWine(
            id: 3,
            label: .shelfLabel(
                name: "Brut Réserve", domain: "Billecart-Salmon", vintage: nil,
                appellation: "Champagne", color: .white
            ),
            count: 1,
            boxes: [CGRect(x: 0.79, y: 0.1, width: 0.09, height: 0.8)],
            inCellar: 0
        ),
        DetectedWine(
            id: 4,
            label: .shelfLabel(
                name: "", domain: nil, vintage: nil, appellation: nil, color: nil,
                recognized: false
            ),
            count: 1,
            boxes: [CGRect(x: 0.89, y: 0.1, width: 0.09, height: 0.8)],
            inCellar: 0
        ),
    ]
}
