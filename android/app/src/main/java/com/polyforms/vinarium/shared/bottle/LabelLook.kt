package com.polyforms.vinarium.shared.bottle

import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.WineColor

/** The house style a label is drawn in, as the API names it. */
enum class LabelFamily {
    CHATEAU, BURGUNDY, CHAMPAGNE, PROVENCE, SOUTH, ALSACE, SWEET, NATURAL, ITALY, SPIRIT,
    LOIRE, RHONE, SPAIN, PORTUGAL, GERMANY, SPARKLING, NEW_WORLD;

    companion object {
        /** The family the API names, null for one this build does not draw yet. */
        fun of(rawValue: String?): LabelFamily? = entries.firstOrNull { it.name == rawValue }

        /** The family when the API sent none: what the wine says of itself is enough for the broad strokes. */
        fun guess(beverageType: BeverageType, subtype: BeverageSubtype?, color: WineColor?): LabelFamily = when {
            beverageType != BeverageType.WINE -> SPIRIT
            subtype == BeverageSubtype.SPARKLING -> CHAMPAGNE
            subtype in setOf(BeverageSubtype.SWEET, BeverageSubtype.LATE_HARVEST, BeverageSubtype.PORTO, BeverageSubtype.FORTIFIED) -> SWEET
            color == WineColor.ROSE -> PROVENCE
            color == WineColor.WHITE -> BURGUNDY
            else -> CHATEAU
        }
    }
}

enum class Emblem { CASTLE, CREST, KEYS, GRAPES, MOUNTAINS, SUN, STARS, NONE }

/** The foil's colour and how much of a mirror it is. */
enum class Capsule(val colour: Int, val metal: Float) {
    BLACK(0x1B1B1D, 0.2f), BORDEAUX(0x6E1620, 0.45f), GOLD(0xC39A48, 0.6f), BRONZE(0xA8823A, 0.6f),
    CHAMPAGNE(0xCFA957, 0.62f), PINK(0xD3A29B, 0.45f), NAVY(0x1A2340, 0.4f), GREEN(0x1F4A2A, 0.45f),
    TERRACOTTA(0xA0402A, 0.3f), WHITE(0xE8E4D6, 0.15f), CREAM(0xE9E2CF, 0.35f), WOOD(0x5A3A22, 0f),
}

/**
 * One look of a family: the paper, the ink, the accent, a fourth colour the family uses its own way
 * (the sun, the sash, the stamp, the river, the tiles), its emblem, a frame, a band.
 */
data class LabelLook(
    val family: LabelFamily,
    val paper: Int,
    val ink: Int,
    val accent: Int,
    val mark: Int,
    val capsule: Capsule,
    val emblem: Emblem = Emblem.NONE,
    val framed: Boolean = true,
    val banded: Boolean = false,
    /** An old vintage: the paper yellowed and foxed. */
    val aged: Boolean = false,
) {
    companion object {
        private val known = LabelFamily.entries.associateWith(::made)

        /**
         * The nine looks of each family, in the order the wine's id picks them: a wine always wears
         * the same label and two neighbours rarely match. Same table as `BottleLabel.swift`.
         */
        fun looks(family: LabelFamily): List<LabelLook> = known.getValue(family)

        private fun made(family: LabelFamily): List<LabelLook> {
            fun look(
                paper: Int, ink: Int, accent: Int, mark: Int, capsule: Capsule,
                emblem: Emblem = Emblem.NONE, framed: Boolean = true, banded: Boolean = false,
            ) = LabelLook(family, paper, ink, accent, mark, capsule, emblem, framed, banded)
            return when (family) {
                LabelFamily.CHATEAU -> listOf(
                    look(0xF3EAD6, 0x3A2C1C, 0xB08A3C, 0, Capsule.BORDEAUX, emblem = Emblem.CASTLE),
                    look(0xFBFAF6, 0x111111, 0x8E8E93, 0, Capsule.BLACK, emblem = Emblem.CREST),
                    look(0xEDE3CC, 0x5A1620, 0x8A6A30, 0, Capsule.BORDEAUX, emblem = Emblem.CASTLE),
                    look(0x1A1A1C, 0xD7B45A, 0xD7B45A, 0, Capsule.BLACK),
                    look(0xF2ECDF, 0x1C2440, 0x1C2440, 0, Capsule.NAVY, emblem = Emblem.CREST, framed = false),
                    look(0xFBFAF6, 0x1A1A1A, 0x9A1B24, 0, Capsule.BORDEAUX, emblem = Emblem.CASTLE, banded = true),
                    look(0xE9E4D8, 0x2B3A2A, 0x2B3A2A, 0, Capsule.GREEN, emblem = Emblem.CASTLE, framed = false),
                    look(0x5A1620, 0xE8D3A0, 0xE8D3A0, 0, Capsule.BORDEAUX, emblem = Emblem.CREST),
                    look(0xF7F3EA, 0x1A1A1A, 0x1C2440, 0, Capsule.NAVY, banded = true),
                )
                LabelFamily.BURGUNDY -> listOf(
                    look(0xF8F5EE, 0x1C1A17, 0x8C1C22, 0, Capsule.GOLD),
                    look(0xFFFFFF, 0x111111, 0x6B6B6B, 0, Capsule.WHITE),
                    look(0xF4EEDF, 0x2B2620, 0x7A5A1E, 0, Capsule.BRONZE),
                    look(0xF6F1E4, 0x1C2440, 0x1C2440, 0, Capsule.NAVY),
                    look(0xEFE6D2, 0x3A2C1C, 0x8C1C22, 0, Capsule.BORDEAUX),
                    look(0xFAF7F0, 0x0F3A2A, 0x0F3A2A, 0, Capsule.GREEN),
                    look(0xF8F5EE, 0x1C1A17, 0x8C1C22, 0, Capsule.BORDEAUX, banded = true),
                    look(0xFFFFFF, 0x1C2440, 0x1C2440, 0, Capsule.NAVY, emblem = Emblem.CREST),
                    look(0xF4EEDF, 0x2B2620, 0x0F3A2A, 0, Capsule.GREEN, emblem = Emblem.CREST, banded = true),
                )
                LabelFamily.CHAMPAGNE -> listOf(
                    look(0x16181F, 0xD7B45A, 0xD7B45A, 0, Capsule.CHAMPAGNE),
                    look(0xF6F1E4, 0x1C1A17, 0x1C1A17, 0, Capsule.GOLD),
                    look(0x0E2A20, 0xD7B45A, 0xD7B45A, 0, Capsule.GREEN),
                    look(0xFFFFFF, 0x0B1020, 0x0B1020, 0, Capsule.NAVY),
                    look(0x5A0E18, 0xE8D3A0, 0xE8D3A0, 0, Capsule.BORDEAUX),
                    look(0x1A1A1A, 0xF2F2F2, 0xF2F2F2, 0, Capsule.BLACK),
                    look(0xF6F1E4, 0x5A1620, 0x5A1620, 0, Capsule.BORDEAUX, banded = true),
                    look(0xFFFFFF, 0x1C1A17, 0x1C1A17, 0, Capsule.GOLD, emblem = Emblem.CREST),
                    look(0x0B1020, 0xE8D3A0, 0xE8D3A0, 0, Capsule.NAVY, emblem = Emblem.CREST, banded = true),
                )
                LabelFamily.PROVENCE -> listOf(
                    look(0xFBF6F0, 0x5A3A36, 0x5A3A36, 0xE9967A, Capsule.PINK),
                    look(0xFFFFFF, 0x2F4A5A, 0x2F4A5A, 0x9CC3D5, Capsule.WHITE),
                    look(0xF7F0E6, 0x6A4A2E, 0x6A4A2E, 0xE8B04A, Capsule.CREAM),
                    look(0xFDF3F1, 0x7A2E3A, 0x7A2E3A, 0xD9677A, Capsule.PINK),
                    look(0xF4F6F1, 0x3E5A3A, 0x3E5A3A, 0xA8C49A, Capsule.CREAM),
                    look(0xFFFBF5, 0x5A3A36, 0x5A3A36, 0xF2C28A, Capsule.GOLD),
                    look(0xFFFFFF, 0x2F4A5A, 0x2F4A5A, 0x9CC3D5, Capsule.WHITE, banded = true),
                    look(0xFBF6F0, 0x7A2E3A, 0x7A2E3A, 0xD9677A, Capsule.PINK, framed = false, banded = true),
                    look(0xF7F0E6, 0x5A3A36, 0x5A3A36, 0xE8B04A, Capsule.CREAM, framed = false),
                )
                LabelFamily.SOUTH -> listOf(
                    look(0xD6BC94, 0x241C14, 0x8C2A1E, 0x8C2A1E, Capsule.BLACK),
                    look(0xE8DCC4, 0x2B2620, 0x5A1622, 0x5A1622, Capsule.BORDEAUX),
                    look(0xC9B08A, 0x1E1A14, 0x2F3A5A, 0x2F3A5A, Capsule.NAVY),
                    look(0xEFE6D2, 0x3A2C1C, 0xA8442A, 0xA8442A, Capsule.TERRACOTTA),
                    look(0xDCCDB0, 0x1C2440, 0x8C2A1E, 0x8C2A1E, Capsule.BLACK),
                    look(0xE4D2A8, 0x2B2016, 0x4A5A2A, 0x4A5A2A, Capsule.GREEN),
                    look(0xE8DCC4, 0x2B2620, 0x8C2A1E, 0x8C2A1E, Capsule.BORDEAUX, banded = true),
                    look(0xD6BC94, 0x241C14, 0x2F3A5A, 0x2F3A5A, Capsule.NAVY, emblem = Emblem.CREST),
                    look(0xEFE6D2, 0x3A2C1C, 0x4A5A2A, 0x4A5A2A, Capsule.GREEN, emblem = Emblem.CREST, banded = true),
                )
                LabelFamily.ALSACE -> listOf(
                    look(0xF7F4EC, 0x1C1A17, 0x2F5D3A, 0x2F5D3A, Capsule.GREEN),
                    look(0xFFFFFF, 0x111111, 0x1C2440, 0x1C2440, Capsule.NAVY),
                    look(0xF4EEDF, 0x2B2620, 0x8C1C22, 0x8C1C22, Capsule.BORDEAUX),
                    look(0xF7F4EC, 0x1C1A17, 0xB08A3C, 0xB08A3C, Capsule.GOLD),
                    look(0xFAF7F0, 0x2B2620, 0x2B2620, 0x2B2620, Capsule.BLACK),
                    look(0xF2F0E8, 0x1C2440, 0x3E6A8A, 0x3E6A8A, Capsule.WHITE),
                    look(0xF7F4EC, 0x1C1A17, 0x8C1C22, 0x8C1C22, Capsule.BORDEAUX, banded = true),
                    look(0xFFFFFF, 0x111111, 0x2F5D3A, 0x2F5D3A, Capsule.GREEN, emblem = Emblem.CREST),
                    look(0xF2F0E8, 0x1C2440, 0xB08A3C, 0xB08A3C, Capsule.GOLD, emblem = Emblem.CREST, banded = true),
                )
                LabelFamily.SWEET -> listOf(
                    look(0xF1E6C4, 0x3A2C14, 0xA07A24, 0, Capsule.GOLD),
                    look(0xFBF6E8, 0x2B2016, 0xB08A3C, 0, Capsule.BRONZE),
                    look(0x1A1A1C, 0xD7B45A, 0xD7B45A, 0, Capsule.GOLD),
                    look(0xF4EAD2, 0x5A1620, 0xA07A24, 0, Capsule.BORDEAUX),
                    look(0xFFFDF6, 0x1C2440, 0xB08A3C, 0, Capsule.CREAM),
                    look(0xEADBB4, 0x3A2C14, 0x8A6A30, 0, Capsule.CHAMPAGNE),
                    look(0xFBF6E8, 0x3A2C14, 0xA07A24, 0, Capsule.GOLD, banded = true),
                    look(0x1A1A1C, 0xE8D3A0, 0xE8D3A0, 0, Capsule.CHAMPAGNE, emblem = Emblem.CREST),
                    look(0xF4EAD2, 0x5A1620, 0x8A6A30, 0, Capsule.BORDEAUX, emblem = Emblem.CREST, banded = true),
                )
                LabelFamily.NATURAL -> listOf(
                    look(0xC4532F, 0xFFF6EA, 0xFFF6EA, 0xF0C27A, Capsule.TERRACOTTA),
                    look(0x2F5D3A, 0xF6F1E4, 0xF6F1E4, 0xF2D27A, Capsule.GREEN),
                    look(0xF2D27A, 0x1C1A17, 0x1C1A17, 0xC4532F, Capsule.GOLD),
                    look(0x1C2440, 0xF6F1E4, 0xF6F1E4, 0xE9967A, Capsule.NAVY),
                    look(0xE9E1D0, 0x1C1A17, 0x1C1A17, 0x2F5D3A, Capsule.CREAM),
                    look(0x8C1C22, 0xFFF6EA, 0xFFF6EA, 0xF2C2B0, Capsule.BORDEAUX),
                    look(0xF2D27A, 0x1C1A17, 0x1C1A17, 0x2F5D3A, Capsule.GREEN, banded = true),
                    look(0xE9E1D0, 0x8C1C22, 0x8C1C22, 0x8C1C22, Capsule.BORDEAUX, banded = true),
                    look(0x3E5A3A, 0xF6F1E4, 0xF6F1E4, 0xE9967A, Capsule.TERRACOTTA, banded = true),
                )
                LabelFamily.ITALY -> listOf(
                    look(0xF6F3EC, 0x1F1A17, 0x7A1A22, 0xC9A7C7, Capsule.BORDEAUX),
                    look(0xFFFFFF, 0x111111, 0x2F5D3A, 0x8FB89A, Capsule.BLACK),
                    look(0xF1E8D6, 0x2B2016, 0x8C6A2A, 0xC9A7C7, Capsule.BRONZE),
                    look(0x1A1A1C, 0xE8D3A0, 0xE8D3A0, 0x8FB89A, Capsule.BLACK),
                    look(0xF4EEDF, 0x1C2440, 0x1C2440, 0xC9A7C7, Capsule.NAVY),
                    look(0xFBF8F0, 0x3A2C1C, 0x9A1B24, 0xD9C27A, Capsule.GOLD),
                    look(0xF6F3EC, 0x1F1A17, 0x7A1A22, 0xC9A7C7, Capsule.BORDEAUX, emblem = Emblem.CASTLE),
                    look(0xFFFFFF, 0x1C2440, 0x1C2440, 0x8FB89A, Capsule.NAVY, banded = true),
                    look(0xF1E8D6, 0x3A2C1C, 0x2F5D3A, 0xD9C27A, Capsule.GREEN, emblem = Emblem.CASTLE, banded = true),
                )
                LabelFamily.SPIRIT -> listOf(
                    look(0x141414, 0xD7B45A, 0xD7B45A, 0, Capsule.WOOD),
                    look(0xF2ECDF, 0x1C1A17, 0x1C1A17, 0, Capsule.BLACK),
                    look(0x0B1020, 0xE8D3A0, 0xE8D3A0, 0, Capsule.NAVY),
                    look(0x2A1A0E, 0xE9C98A, 0xE9C98A, 0, Capsule.WOOD),
                    look(0xFFFFFF, 0x111111, 0x111111, 0, Capsule.BLACK),
                    look(0x0E2414, 0xD7B45A, 0xD7B45A, 0, Capsule.GREEN),
                    look(0xF2ECDF, 0x1C1A17, 0x1C1A17, 0, Capsule.WOOD, banded = true),
                    look(0x141414, 0xE9C98A, 0xE9C98A, 0, Capsule.BLACK, emblem = Emblem.CREST, framed = false),
                    look(0x0B1020, 0xF2F2F2, 0xF2F2F2, 0, Capsule.NAVY, framed = false, banded = true),
                )
                LabelFamily.LOIRE -> listOf(
                    look(0xF7F4EC, 0x1C2B3A, 0x3E6A8A, 0x3E6A8A, Capsule.NAVY),
                    look(0xFFFFFF, 0x1C1A17, 0x2F5D3A, 0x2F5D3A, Capsule.GREEN),
                    look(0xF2ECDF, 0x3A2C1C, 0x8C6A2A, 0x8C6A2A, Capsule.BRONZE, banded = true),
                    look(0x1C2440, 0xF2ECDF, 0xA8C4D8, 0xA8C4D8, Capsule.NAVY),
                    look(0xEEF2EE, 0x1E3A2E, 0x4A7A5A, 0x4A7A5A, Capsule.WHITE, banded = true),
                    look(0xFAF7F0, 0x5A1620, 0x8C1C22, 0x8C1C22, Capsule.BORDEAUX),
                    look(0xF4F0E6, 0x1C2440, 0xB08A3C, 0xB08A3C, Capsule.GOLD, banded = true),
                    look(0xE9E4D8, 0x2B2620, 0x6A7A8A, 0x6A7A8A, Capsule.CREAM, emblem = Emblem.CREST),
                    look(0xFFFFFF, 0x0F3A2A, 0x0F3A2A, 0x9CC3D5, Capsule.GREEN, framed = false, banded = true),
                )
                LabelFamily.RHONE -> listOf(
                    look(0xEFE3C8, 0x3A1E14, 0x8C2A1E, 0x8C2A1E, Capsule.BORDEAUX, emblem = Emblem.KEYS),
                    look(0xF6F1E4, 0x1C1A17, 0x7A5A1E, 0x7A5A1E, Capsule.GOLD, emblem = Emblem.KEYS),
                    look(0x1A1A1C, 0xD7B45A, 0xD7B45A, 0xD7B45A, Capsule.BLACK, emblem = Emblem.KEYS),
                    look(0xE8DCC4, 0x2B2016, 0x5A1622, 0x5A1622, Capsule.BORDEAUX, emblem = Emblem.KEYS, banded = true),
                    look(0xF4EEDF, 0x1C2440, 0x1C2440, 0x8C2A1E, Capsule.NAVY, emblem = Emblem.CREST),
                    look(0xDCCDB0, 0x241C14, 0x8C2A1E, 0x8C2A1E, Capsule.BLACK, emblem = Emblem.KEYS, framed = false),
                    look(0xFBF8F0, 0x3A2C1C, 0xA8442A, 0xA8442A, Capsule.TERRACOTTA, emblem = Emblem.KEYS, banded = true),
                    look(0x2A1418, 0xE8D3A0, 0xE8D3A0, 0xE8D3A0, Capsule.BORDEAUX, emblem = Emblem.CREST),
                    look(0xF1E8D6, 0x2B2620, 0x4A5A2A, 0x4A5A2A, Capsule.GREEN, emblem = Emblem.KEYS),
                )
                LabelFamily.SPAIN -> listOf(
                    look(0xF4EAD2, 0x2B1A10, 0x9A1B24, 0xC9A34E, Capsule.BORDEAUX),
                    look(0xFBF8F0, 0x1C1A17, 0x9A1B24, 0xC9A34E, Capsule.GOLD),
                    look(0x1A1A1C, 0xE8D3A0, 0xB08A3C, 0xC9A34E, Capsule.BLACK),
                    look(0xEFE6D2, 0x3A1E14, 0x2F3A5A, 0xC9A34E, Capsule.NAVY),
                    look(0xF7F1E2, 0x5A1620, 0x5A1620, 0xB08A3C, Capsule.BORDEAUX, emblem = Emblem.CREST),
                    look(0xFFFFFF, 0x111111, 0x111111, 0x8E8E93, Capsule.BLACK),
                    look(0xE9DCC0, 0x2B2016, 0x8C2A1E, 0xD7B45A, Capsule.BRONZE),
                    look(0x5A1620, 0xF2E6C8, 0xD7B45A, 0xC9A34E, Capsule.GOLD, framed = false),
                    look(0xF2ECDF, 0x1C2440, 0x9A1B24, 0xC9A34E, Capsule.NAVY, emblem = Emblem.CREST),
                )
                LabelFamily.PORTUGAL -> listOf(
                    look(0xFBF9F4, 0x1C2440, 0x1C2440, 0x1F4E9A, Capsule.NAVY),
                    look(0xF4EEDF, 0x2B2016, 0x7A1A22, 0x1F4E9A, Capsule.BORDEAUX),
                    look(0xFFFFFF, 0x111111, 0x1F4E9A, 0x1F4E9A, Capsule.NAVY, banded = true),
                    look(0x1C2440, 0xF2ECDF, 0xF2ECDF, 0x2E6AC0, Capsule.NAVY, framed = false),
                    look(0xF6F1E4, 0x3A2C1C, 0x8C6A2A, 0xC2862A, Capsule.GOLD),
                    look(0xFBF9F4, 0x0F3A2A, 0x0F3A2A, 0x2F6A4A, Capsule.GREEN, framed = false),
                    look(0xEFE6D2, 0x5A1620, 0x5A1620, 0x1F4E9A, Capsule.BORDEAUX, banded = true),
                    look(0xFFFFFF, 0x1C2440, 0x1C2440, 0x1F4E9A, Capsule.WHITE, framed = false),
                    look(0xF4EEDF, 0x241C14, 0x8C2A1E, 0x8C2A1E, Capsule.TERRACOTTA, banded = true),
                )
                LabelFamily.GERMANY -> listOf(
                    look(0xFFFFFF, 0x111111, 0x8C1C22, 0x8C1C22, Capsule.GOLD, emblem = Emblem.GRAPES),
                    look(0xF7F4EC, 0x1C2440, 0x1C2440, 0x1C2440, Capsule.NAVY, emblem = Emblem.GRAPES, framed = false),
                    look(0xFFFFFF, 0x111111, 0xC8102E, 0xC8102E, Capsule.WHITE, banded = true),
                    look(0x1A1A1C, 0xF2F2F2, 0xD7B45A, 0xD7B45A, Capsule.BLACK, emblem = Emblem.GRAPES),
                    look(0xF4EEDF, 0x2B2620, 0x2F5D3A, 0x2F5D3A, Capsule.GREEN, emblem = Emblem.CREST),
                    look(0xFAF7F0, 0x1C1A17, 0x7A5A1E, 0x7A5A1E, Capsule.BRONZE, emblem = Emblem.GRAPES, framed = false),
                    look(0xF2F0E8, 0x1C2440, 0x1C2440, 0xC8102E, Capsule.NAVY, emblem = Emblem.GRAPES, banded = true),
                    look(0xEFE6D2, 0x3A2C1C, 0x8C1C22, 0x8C1C22, Capsule.BORDEAUX, emblem = Emblem.CREST, framed = false),
                    look(0xFFFFFF, 0x0F3A2A, 0x0F3A2A, 0x0F3A2A, Capsule.GREEN, emblem = Emblem.GRAPES),
                )
                LabelFamily.NEW_WORLD -> listOf(
                    look(0xFFFFFF, 0x1A1A1A, 0x1A1A1A, 0x1A1A1A, Capsule.BLACK, emblem = Emblem.MOUNTAINS),
                    look(0xF2ECDF, 0x2B2620, 0xB5502E, 0xB5502E, Capsule.TERRACOTTA, emblem = Emblem.SUN),
                    look(0x111111, 0xF2F2F2, 0xD7B45A, 0xD7B45A, Capsule.BLACK, emblem = Emblem.STARS),
                    look(0xEEF1EC, 0x1E3A2E, 0x1E3A2E, 0x7FA088, Capsule.GREEN, emblem = Emblem.MOUNTAINS),
                    look(0xFBF6EE, 0x1C2440, 0x1C2440, 0xE8B04A, Capsule.NAVY, emblem = Emblem.SUN),
                    look(0xFFFFFF, 0x1C2440, 0x1C2440, 0x1C2440, Capsule.WHITE, emblem = Emblem.STARS),
                    look(0xF4EAD8, 0x3A2C1C, 0x8C2A1E, 0x8C2A1E, Capsule.BORDEAUX, emblem = Emblem.MOUNTAINS),
                    look(0x1C2440, 0xF2ECDF, 0xE8B04A, 0xE8B04A, Capsule.NAVY, emblem = Emblem.SUN),
                    look(0xFAF7F0, 0x111111, 0x8C1C22, 0x8C1C22, Capsule.BLACK, emblem = Emblem.STARS),
                )
                LabelFamily.SPARKLING -> listOf(
                    look(0xFFFFFF, 0x1C1A17, 0x1C1A17, 0xC9A34E, Capsule.GOLD),
                    look(0xF6F1E4, 0x1C2440, 0x1C2440, 0x1C2440, Capsule.NAVY),
                    look(0x111111, 0xF2F2F2, 0xF2F2F2, 0xD7B45A, Capsule.BLACK),
                    look(0xFFFFFF, 0x0F3A2A, 0x0F3A2A, 0x8FB89A, Capsule.GREEN, banded = true),
                    look(0xFDF3F1, 0x5A2A36, 0x5A2A36, 0xD9677A, Capsule.PINK),
                    look(0xF2F0E8, 0x111111, 0x111111, 0x3E6A8A, Capsule.WHITE, banded = true),
                    look(0x0E2A20, 0xE8D3A0, 0xE8D3A0, 0xE8D3A0, Capsule.GREEN, framed = false),
                    look(0xFFFBF5, 0x3A2C1C, 0x3A2C1C, 0xE8B04A, Capsule.CHAMPAGNE, banded = true),
                    look(0x1C2440, 0xF2ECDF, 0xF2ECDF, 0xC9A7C7, Capsule.NAVY),
                )
            }
        }
    }
}
