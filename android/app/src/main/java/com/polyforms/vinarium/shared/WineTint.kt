package com.polyforms.vinarium.shared

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Color
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * The colours the home and the wine page share, after the wine's colour: the tile a bottle stands
 * on in a row and the dot that says the colour. One place, so a wine wears the same colours on every
 * screen (`WineTint.swift`).
 */
enum class WineTint(private val light: Long, private val dark: Long, /** The small dot beside the region. */ val swatch: Color) {
    RED(0xFFF8E3EA, 0xFFDDC3CD, Color(0xFF8B1E36)),
    WHITE(0xFFE9F2EC, 0xFFCAD8CF, Color(0xFFC09938)),
    ROSE(0xFFFCE5EB, 0xFFE2C6CF, Color(0xFFE59887)),
    SPARKLING(0xFFE4EFF4, 0xFFC6D6DF, Color(0xFFCDA547)),
    OTHER(0xFFF4E8E4, 0xFFD8C9C4, Color(0xFFB0782E));

    /**
     * The card a bottle stands on: a pale tint of the wine's colour, a shade dimmer in the dark but
     * still light, so the bottle keeps its light.
     */
    val tile: Color
        @Composable @ReadOnlyComposable get() = Color(if (Vinarium.colors.isDark) dark else light)

    companion object {
        /** What is written on a tile: dark in both appearances, as the tile is pale. */
        val tileInk = Color(0xFF43192A)

        fun of(type: BeverageType, subtype: BeverageSubtype? = null, color: WineColor?): WineTint = when {
            type != BeverageType.WINE -> OTHER
            subtype == BeverageSubtype.SPARKLING -> SPARKLING
            color == WineColor.WHITE -> WHITE
            color == WineColor.ROSE -> ROSE
            else -> RED
        }
    }
}
