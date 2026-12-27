package com.polyforms.vinarium.shared

import com.polyforms.vinarium.shared.vineyard.VineyardAtlas
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Test

/** The cases of `scripts/landscapes/main.swift`: a wine stands in the same landscape on both phones. */
class VineyardAtlasTest {
    private val atlas = VineyardAtlas.of(File("../../ios/Vinarium/Resources/Landscapes/landscapes.json").readText())

    /** Country, appellation, region, then the landscape expected. */
    private val cases = listOf(
        listOf("FR", "Pouilly-Fumé AOP", "Loire", "fr-pouilly"), listOf("FR", "Pouilly Fuisse", "Bourgogne", "fr-maconnais"),
        listOf("FR", "AOC CÔTE-RÔTIE", "Rhône", "fr-rhone-nord"), listOf("FR", "Châteauneuf-du-Pape", "Rhône", "fr-rhone-sud"),
        listOf("FR", "Montrachet", "Bourgogne", "fr-beaune"), listOf("FR", "Pomerol", "Bordeaux", "fr-pomerol"),
        listOf("FR", "", "Bordeaux", "fr-bordelais"), listOf("FR", "Cassis", "Provence", "fr-bandol"),
        listOf("FR", "Sauternes", "Bordeaux", "fr-sauternes"), listOf("PT", "Porto", "", "pt-douro"),
        listOf("US", "Oakville", "California", "us-napa"), listOf("AR", "Valle de Uco", "", "ar-mendoza"),
        listOf("IT", "Barolo DOCG", "Piemonte", "it-langhe"), listOf("DE", "Mosel", "", "de-mosel"),
        listOf("JP", "", "山梨県", "jp-yamanashi"), listOf("NZ", "", "Marlborough", "nz-marlborough"),
        listOf("ES", "Cava", "", "neutre"), listOf("IT", "Montepulciano", "", "neutre"),
        listOf("FR", "Napa", "Bordeaux", "neutre"), listOf("", "Merlot", "", "neutre"),
        listOf("", "Malbec", "", "neutre"), listOf("", "", "", "neutre"),
        listOf("US", "", "California", "neutre"), listOf("FR", "Porto Vecchio", "Corse", "fr-corse-sud"),
        listOf("IT", "Etna Rosso", "Sicilia", "it-etna"), listOf("ES", "Rioja Reserva", "", "es-rioja"),
        listOf("US", "Willamette Valley", "Oregon", "us-willamette"), listOf("CH", "Dézaley", "Vaud", "ch-lavaux"),
        listOf("FR", "Moulin-à-Vent", "", "fr-beaujolais"), listOf("ZA", "Stellenbosch", "", "za-stellenbosch"),
        listOf("AU", "Barossa Valley", "", "au-barossa"), listOf("IT", "Chianti Classico", "Toscana", "it-chianti"),
        listOf("AR", "Mendoza", "", "ar-mendoza"), listOf("CA", "Niagara Peninsula", "Ontario", "ca-niagara"),
        listOf("FR", "Porto-Vecchio", "", "fr-corse-sud"), listOf("", "Porto-Vecchio", "", "fr-corse-sud"),
        listOf("PT", "Vinho do Porto", "", "pt-douro"), listOf("FR", "Pouilly-sur-Loire", "Loire", "fr-pouilly"),
        listOf("FR", "Muscat du Cap Corse", "", "fr-corse"), listOf("France", "Margaux", "Bordeaux", "fr-medoc"),
        listOf("フランス", "Margaux", "", "fr-medoc"), listOf("Francia", "Margaux", "", "fr-medoc"),
        listOf("FRA", "Margaux", "", "fr-medoc"), listOf("Deutschland", "Mosel", "", "de-mosel"),
        listOf("ドイツ", "", "Mosel", "de-mosel"), listOf("Allemagne", "", "Mosel", "de-mosel"),
        listOf("États-Unis", "Oakville", "", "us-napa"), listOf("USA", "", "Willamette Valley", "us-willamette"),
        listOf("日本", "", "山梨県", "jp-yamanashi"), listOf("España", "Rioja", "", "es-rioja"),
        listOf("Portugal", "Douro", "", "pt-douro"), listOf("Italia", "Barolo", "", "it-langhe"),
        listOf("Italie", "Etna DOC", "", "it-etna"), listOf("Italie", "Margaux", "", "neutre"),
        listOf("Atlantis", "Margaux", "", "neutre"), listOf("ES", "", "Bordeaux", "neutre"),
        listOf("", "Saint-Émilion Grand Cru", "", "fr-saint-emilion"), listOf("", "", "Vallée de la Loire", "fr-loire"),
        listOf("", "Côtes du Rhône Villages AOC", "", "fr-rhone"), listOf("", "Cabernet Sauvignon", "", "neutre"),
        listOf("", "Rosé", "", "neutre"), listOf("", "", "Vin de France", "neutre"),
    )

    @Test
    fun `an origin gives its landscape`() {
        val wrong = cases.filter { (country, appellation, region, expected) -> atlas.landscape(country, appellation, region).id != expected }
        assertEquals(emptyList<List<String>>(), wrong)
    }

    @Test
    fun `every alias of the catalogue finds its own picture`() {
        val wrong = atlas.entries.flatMap { entry -> entry.aliases.filter { atlas.landscape(entry.country, it, null).id != entry.id } }
        assertEquals(emptyList<String>(), wrong)
    }
}
