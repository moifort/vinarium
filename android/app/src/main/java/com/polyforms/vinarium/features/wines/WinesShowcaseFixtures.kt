package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.features.wines.WinesShowcase.Advice
import com.polyforms.vinarium.features.wines.WinesShowcase.Bottle
import com.polyforms.vinarium.features.wines.WinesShowcase.Card
import com.polyforms.vinarium.features.wines.WinesShowcase.Drink
import com.polyforms.vinarium.features.wines.WinesShowcase.Figures
import com.polyforms.vinarium.features.wines.WinesShowcase.Kind
import com.polyforms.vinarium.features.wines.WinesShowcase.Memory
import com.polyforms.vinarium.features.wines.WinesShowcase.RatingLevel
import com.polyforms.vinarium.features.wines.WinesShowcase.Section
import com.polyforms.vinarium.graphql.type.Country
import com.polyforms.vinarium.graphql.type.Region
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.bottle.LabelFamily
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** The approved mockup's page, for the previews and the debug pages (`WinesShowcaseFixtures.swift`). */
object WinesShowcaseFixtures {
    val mouches = Bottle("mou", "Clos des Mouches", color = WineColor.WHITE, producer = "Joseph Drouhin", vintage = 2019, appellation = "Beaune", region = "Bourgogne", country = "France", labelFamily = LabelFamily.BURGUNDY)
    val brut = Bottle("bru", "Brut Réserve", subtype = BeverageSubtype.SPARKLING, color = WineColor.WHITE, producer = "Billecart-Salmon", appellation = "Champagne", region = "Champagne", country = "France", labelFamily = LabelFamily.CHAMPAGNE)
    val lagavulin = Bottle("lag", "Lagavulin 16", BeverageType.SPIRIT, BeverageSubtype.WHISKY, producer = "Lagavulin", country = "Écosse", labelFamily = LabelFamily.SPIRIT)
    val oaked = Bottle("mak", "46 French Oaked", BeverageType.SPIRIT, BeverageSubtype.WHISKY, producer = "Maker’s Mark", country = "États-Unis", labelFamily = LabelFamily.SPIRIT)
    val chouffe = Bottle("cho", "La Chouffe", BeverageType.BEER, BeverageSubtype.BLONDE, producer = "Brasserie d’Achouffe", country = "Belgique")
    val pavillon = Bottle("pav", "Pavillon Rouge", color = WineColor.RED, producer = "Château Margaux", vintage = 2015, appellation = "Margaux", region = "Bordeaux", country = "France", labelFamily = LabelFamily.CHATEAU)
    val hune = Bottle("hun", "Clos Sainte Hune", color = WineColor.WHITE, producer = "Trimbach", vintage = 2019, region = "Alsace", country = "France", labelFamily = LabelFamily.ALSACE)
    val pierrelles = Bottle("pie", "Les Pierrelles", color = WineColor.RED, producer = "Domaine Belle", vintage = 2020, region = "Rhône", country = "France", labelFamily = LabelFamily.RHONE)

    private val ratings = listOf(RatingLevel(5, 3), RatingLevel(4, 4), RatingLevel(3, 2))
    private val advice = listOf(
        Advice(mouches, "Marie", "Le blanc du mariage de Léa. À goûter absolument."),
        Advice(brut, "Paul", "Fin, jamais lourd. Mon champagne d’apéritif."),
        Advice(lagavulin, "Camille"),
    )
    private val regions = Section(
        Drink.WINE,
        listOf(Card.Region("Bourgogne"), Card.Region("Bordeaux"), Card.Country("Italie", "it-chianti"), Card.Region("Rhône"), Card.Region("Alsace"), Card.Region("Provence"), Card.Abroad("es-rioja")),
    )
    private val beers =
        Section(Drink.BEER, listOf(BeverageSubtype.BLONDE, BeverageSubtype.IPA, BeverageSubtype.AMBER, BeverageSubtype.BLANCHE, BeverageSubtype.STOUT, BeverageSubtype.TRIPLE).map { Card.Style(BeverageType.BEER, it) })
    private val spirits = Section(
        Drink.SPIRIT, listOf(BeverageSubtype.WHISKY, BeverageSubtype.RUM, BeverageSubtype.GIN, BeverageSubtype.COGNAC, BeverageSubtype.TEQUILA).map { Card.Style(BeverageType.SPIRIT, it) },
    )

    val wine = WinesShowcase(
        Figures(106, 110, 7, 20), Drink.WINE, listOf(pierrelles, mouches), ratings,
        listOf(Kind.RED, Kind.WHITE, Kind.SPARKLING, Kind.SWEET, Kind.SPIRIT, Kind.ROSE, Kind.BEER), advice,
        listOf(Memory(pavillon, yearAgo(1), 5, listOf("Camille", "Paul")), Memory(hune, yearAgo(3), 5, listOf("Marie")), Memory(pierrelles, yearAgo(6), 4)),
        listOf(regions),
    )
    val beer = WinesShowcase(
        Figures(94, 102, 9, 16), Drink.BEER, listOf(chouffe, pierrelles), ratings, listOf(Kind.BEER, Kind.RED, Kind.SPIRIT, Kind.WHITE),
        listOf(Advice(chouffe, "Hugo", "Légère et fruitée. Parfaite après le marché."), advice[0]), listOf(Memory(chouffe, yearAgo(1), 4, listOf("Hugo", "Léa"))), listOf(beers),
    )
    val spirit = WinesShowcase(
        Figures(79, 57, 8, 12), Drink.SPIRIT, listOf(oaked, brut), ratings, listOf(Kind.SPIRIT, Kind.RED, Kind.BEER, Kind.SAKE, Kind.WHITE),
        listOf(Advice(lagavulin, "Camille", "Pour un soir d’hiver, avec du chocolat noir.")),
        listOf(Memory(oaked, yearAgo(1), 3, listOf("Paul")), Memory(hune, yearAgo(3), 5, listOf("Marie"))), listOf(spirits),
    )
    val everything = wine.copy(
        figures = Figures(279, 240, 14, 38), gifts = listOf(brut, chouffe),
        kinds = listOf(Kind.BEER, Kind.RED, Kind.SPIRIT, Kind.WHITE, Kind.ROSE, Kind.SPARKLING, Kind.SAKE, Kind.SWEET, Kind.CIDER, Kind.OTHER), sections = listOf(regions, beers, spirits),
    )

    /** Every beer and spirit style, to check each landscape under its name. */
    val styles = WinesShowcase(
        sections = listOf(
            Section(Drink.BEER, BeverageSubtype.allowed(BeverageType.BEER).map { Card.Style(BeverageType.BEER, it) }),
            Section(Drink.SPIRIT, BeverageSubtype.allowed(BeverageType.SPIRIT).map { Card.Style(BeverageType.SPIRIT, it) }),
        ),
    )

    val list = listOf(
        Wine("w1", "Les Pucelles", color = WineColor.WHITE, domain = "Domaine Leflaive", vintage = 2019, region = "Bourgogne", purchasePrice = 120.0, rating = 4, isFavorite = true, isInCellar = true, updatedAt = Instant.parse("2026-10-12T10:00:00Z")),
        Wine("w2", "Château Margaux", color = WineColor.RED, domain = "Château Margaux", vintage = 2018, region = "Bordeaux", purchasePrice = 450.0, rating = 5, isInCellar = true, updatedAt = Instant.parse("2026-10-08T10:00:00Z")),
        Wine("w3", "Pouilly-Fumé Silex", color = WineColor.WHITE, domain = "Didier Dagueneau", vintage = 2021, region = "Loire", updatedAt = Instant.parse("2026-10-02T10:00:00Z")),
        Wine("w4", "Domaine Tempier", color = WineColor.ROSE, vintage = 2022, region = "Bandol", rating = 3, isInCellar = true, ownerName = "Marie", updatedAt = Instant.parse("2026-09-20T10:00:00Z")),
        Wine("w5", "Hermitage", color = WineColor.RED, domain = "Domaine Jean-Louis Chave", vintage = 2017, region = "Rhône", giftedBy = "Paul Durand", rating = 5, isFavorite = true, updatedAt = Instant.parse("2026-09-14T10:00:00Z")),
        Wine("w6", "La Chouffe", BeverageType.BEER, domain = "Brasserie d'Achouffe", region = "Belgique", updatedAt = Instant.parse("2026-09-02T10:00:00Z")),
    )

    private fun yearAgo(days: Long): Instant = LocalDate.now().minusYears(1).minusDays(days).atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant()
}
