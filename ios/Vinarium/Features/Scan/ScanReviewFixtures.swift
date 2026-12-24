import Foundation

extension ScanResult {
    static let preview = ScanResult(
        recognized: true,
        name: "La Grange des Pères",
        beverageType: .wine,
        domain: "Domaine de la Grange des Pères",
        vintage: 2016,
        appellation: "Pays d'Hérault",
        cuvee: nil,
        region: "Languedoc",
        country: "France",
        color: .red,
        subtype: nil,
        grapeVarieties: ["Syrah", "Mourvèdre", "Cabernet Sauvignon", "Counoise"],
        alcoholContent: 13.5,
        classification: "IGP",
        drinkFrom: 2023,
        drinkUntil: 2036,
        estimatedPrice: 180
    )

    /// Little on the label, nothing found on the web: most tiles ask to be filled in.
    static let previewBeer = ScanResult(
        recognized: true,
        name: "La Chouffe",
        beverageType: .beer,
        domain: "Brasserie d'Achouffe",
        vintage: nil,
        appellation: nil,
        cuvee: nil,
        region: "Wallonie",
        country: "Belgique",
        color: nil,
        subtype: .blonde,
        grapeVarieties: [],
        alcoholContent: 8,
        classification: nil,
        drinkFrom: nil,
        drinkUntil: nil,
        estimatedPrice: nil
    )
}

extension ScanResult {
    static let previewCase = ScanResult.preview.cased(6)
    /// Nothing on the case says how many bottles it holds.
    static let previewCaseUnknown = ScanResult.preview.cased(nil)
}

extension ScanReviewDraft {
    static let preview = ScanReviewDraft(.preview)

    static let previewTasted: ScanReviewDraft = {
        var draft = ScanReviewDraft(
            .preview, location: .init(latitude: 43.6949, longitude: 3.5852, placeName: "Aniane")
        )
        draft.rating = 4
        draft.favorite = true
        draft.company = [.init(name: "Camille Roy"), .init(name: "Julien Blanc")]
        draft.tastingNotes = "Cerise noire et poivre. Encore meilleur après une heure en carafe."
        draft.giver = .init(name: "Léa Martin")
        return draft
    }()
}
