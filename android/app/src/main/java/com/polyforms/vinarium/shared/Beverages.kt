package com.polyforms.vinarium.shared

import androidx.compose.ui.graphics.Color
import kotlinx.serialization.Serializable
import com.polyforms.vinarium.graphql.type.BeverageSubtype as GraphQLSubtype
import com.polyforms.vinarium.graphql.type.BeverageType as GraphQLType
import com.polyforms.vinarium.graphql.type.WineColor as GraphQLColor

/** An unknown value of the API falls back to red, decided here once. */
@Serializable
enum class WineColor(private val key: String, val displayColor: Color) {
    RED("Rouge", Color(0xFF800D1A)),
    WHITE("Blanc", Color(0xFFD9E08C)),
    ROSE("Rosé", Color(0xFFFF6B8C));

    val label: String get() = L(key)
    val graphQL: GraphQLColor get() = GraphQLColor.safeValueOf(name)

    companion object {
        fun of(value: GraphQLColor): WineColor = entries.firstOrNull { it.name == value.rawValue } ?: RED
    }
}

/**
 * What a beverage is within its type (rum, porto, blonde, junmai…). Which values a type accepts is
 * carried by `allowed`, which mirrors the server's SUBTYPES_BY_BEVERAGE.
 */
@Serializable
enum class BeverageSubtype(private val key: String) {
    SPARKLING("Pétillant"), SWEET("Moelleux"), LATE_HARVEST("Vendanges tardives"), VIN_JAUNE("Vin jaune"), PORTO("Porto"),
    FORTIFIED("Vin muté"),
    RUM("Rhum"), WHISKY("Whisky"), GIN("Gin"), VODKA("Vodka"), COGNAC("Cognac"), ARMAGNAC("Armagnac"), TEQUILA("Tequila/Mezcal"),
    LIQUEUR("Liqueur"), EAU_DE_VIE("Eau-de-vie"),
    BLONDE("Blonde"), BLANCHE("Blanche"), AMBER("Ambrée"), BRUNE("Brune"), IPA("IPA"), STOUT("Stout"), PILS("Pils/Lager"), TRIPLE("Triple"),
    JUNMAI("Junmai"), GINJO("Ginjo"), DAIGINJO("Daiginjo"), HONJOZO("Honjozo"), NIGORI("Nigori"),
    BRUT("Brut"), DOUX("Doux"), DEMI_SEC("Demi-sec"), POIRE("Poiré"),
    OTHER("Autre");

    val label: String get() = L(key)

    /** The word of the catalogues shared with iOS: `late-harvest`. */
    val id: String get() = name.lowercase().replace('_', '-')
    val graphQL: GraphQLSubtype get() = GraphQLSubtype.safeValueOf(name)

    /** Sparkling sake reads differently from sparkling wine, though the value is shared. */
    fun label(type: BeverageType): String = if (this == SPARKLING && type == BeverageType.SAKE) L("Saké pétillant") else label

    companion object {
        fun of(value: GraphQLSubtype): BeverageSubtype? = entries.firstOrNull { it.name == value.rawValue }

        fun allowed(type: BeverageType): List<BeverageSubtype> = when (type) {
            BeverageType.WINE -> listOf(SPARKLING, SWEET, LATE_HARVEST, VIN_JAUNE, PORTO, FORTIFIED, OTHER)
            BeverageType.SPIRIT -> listOf(RUM, WHISKY, GIN, VODKA, COGNAC, ARMAGNAC, TEQUILA, LIQUEUR, EAU_DE_VIE, OTHER)
            BeverageType.BEER -> listOf(BLONDE, BLANCHE, AMBER, BRUNE, IPA, STOUT, PILS, TRIPLE, OTHER)
            BeverageType.SAKE -> listOf(JUNMAI, GINJO, DAIGINJO, HONJOZO, NIGORI, SPARKLING, OTHER)
            BeverageType.CIDER -> listOf(BRUT, DOUX, DEMI_SEC, POIRE, OTHER)
            BeverageType.OTHER -> listOf(OTHER)
        }
    }
}

@Serializable
enum class BeverageType(private val key: String, private val producerKey: String, val icon: String, val displayColor: Color) {
    WINE("Vin", "Domaine", "wineglass", Color(0xFF800D1A)),
    SPIRIT("Spiritueux", "Distillerie", "flame", Color(0xFFB87333)),
    BEER("Bière", "Brasserie", "mug", Color(0xFFEDB83B)),
    SAKE("Saké", "Kura", "cup.and.saucer", Color(0xFFD9D9C7)),
    CIDER("Cidre", "Cidrerie", "applelogo", Color(0xFF9EBF38)),
    OTHER("Autre", "Producteur", "questionmark.circle", Color(0xFF8E8E93));

    val label: String get() = L(key)
    val id: String get() = name.lowercase()

    /** The producer goes by a different name depending on the beverage. */
    val producerLabel: String get() = L(producerKey)

    /** A beer never shows a price, wherever it stands. */
    val showsPrice: Boolean get() = this != BEER

    /** First letter of the type, shown in the badge of non-wine beverages. */
    val initial: String get() = label.take(1).uppercase()
    val graphQL: GraphQLType get() = GraphQLType.safeValueOf(name)

    /** An unspecified style still has a useful name, e.g. beer instead of "Other". */
    fun kindLabel(subtype: BeverageSubtype?): String =
        if (subtype == null || subtype == BeverageSubtype.OTHER || subtype !in BeverageSubtype.allowed(this)) label else subtype.label(this)

    companion object {
        fun of(value: GraphQLType): BeverageType = entries.firstOrNull { it.name == value.rawValue } ?: OTHER
    }
}
