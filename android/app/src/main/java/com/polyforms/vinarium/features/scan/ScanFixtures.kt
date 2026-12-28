package com.polyforms.vinarium.features.scan

import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.WineColor

/** The bottles of the iOS debug gallery (`ScanReviewFixtures.swift`). */
object ScanFixtures {
    val wine = ScanResult(
        name = "La Grange des Pères", domain = "Domaine de la Grange des Pères", vintage = 2016, appellation = "Pays d'Hérault", region = "Languedoc", country = "France",
        color = WineColor.RED, grapeVarieties = listOf("Syrah", "Mourvèdre", "Cabernet Sauvignon", "Counoise"), alcoholContent = 13.5, classification = "IGP",
        drinkFrom = 2023, drinkUntil = 2036, estimatedPrice = 180.0,
    )

    /** Little on the label, nothing found on the web: most tiles ask to be filled in. */
    val beer = ScanResult(
        name = "La Chouffe", beverageType = BeverageType.BEER, domain = "Brasserie d'Achouffe", region = "Wallonie", country = "Belgique",
        subtype = BeverageSubtype.BLONDE, alcoholContent = 8.0,
    )
    val case = wine.copy(isCase = true, caseSize = 6)

    /** Nothing on the case says how many bottles it holds. */
    val caseUnknown = wine.copy(isCase = true)

    val tasted = ScanReviewDraft.of(wine, TastingPlace(43.6949, 3.5852, "Aniane")).copy(
        rating = 4, isFavorite = true, company = listOf(TastingCompanion("Camille Roy"), TastingCompanion("Julien Blanc")),
        tastingNotes = "Cerise noire et poivre. Encore meilleur après une heure en carafe.", giver = TastingCompanion("Léa Martin"),
    )
}
