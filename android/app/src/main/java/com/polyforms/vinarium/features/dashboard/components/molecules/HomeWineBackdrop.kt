package com.polyforms.vinarium.features.dashboard.components.molecules

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.WineTint
import com.polyforms.vinarium.shared.components.organisms.ellipticalGradient
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * Diffuse highlights sampled from the wine's colour. The lower edge returns to the ground colour,
 * keeping the caption legible without a separate footer (`HomeWineBackdrop.swift`).
 */
@Composable
fun HomeWineBackdrop(tint: WineTint, modifier: Modifier = Modifier, square: Boolean = false) {
    val isDark = Vinarium.colors.isDark
    val palette = BackdropPalette.of(tint, isDark, square)
    Canvas(modifier.fillMaxSize()) {
        drawRect(palette.ground)
        fun glow(color: Color, x: Float, y: Float) = ellipticalGradient(
            listOf(0f to color.copy(alpha = 0.8f), 1 / 3f to color.copy(alpha = 0.43f), 2 / 3f to color.copy(alpha = 0.1f), 1f to color.copy(alpha = 0f)),
            Offset(size.width * x, size.height * y), size.width * 0.72f, size.height * 0.72f,
        )
        fun halo(color: Color, opacity: Float, x: Float, y: Float, radiusX: Float, radiusY: Float) = ellipticalGradient(
            listOf(0f to color.copy(alpha = opacity), 1f to color.copy(alpha = 0f)), Offset(size.width * x, size.height * y), size.width * radiusX, size.height * radiusY,
        )
        if (square) {
            halo(palette.light, if (isDark) 0.17f else 0.9f, 0.77f, 0.13f, 0.75f, 0.84f)
            halo(palette.wine, palette.wineOpacity, 0.32f, 0.4f, 0.66f, 0.8f)
        } else {
            glow(palette.rim, 0.15f, if (isDark) 0.78f else 0.88f)
            glow(palette.wine, 0.34f, if (isDark) 0.5f else 0.57f)
            glow(palette.light, 0.68f, if (isDark) 0.21f else 0.25f)
        }
    }
}

private class BackdropPalette(ground: Long, wine: Long, light: Long, rim: Long, val wineOpacity: Float) {
    val ground = Color(ground)
    val wine = Color(wine)
    val light = Color(light)
    val rim = Color(rim)

    companion object {
        fun of(tint: WineTint, isDark: Boolean, square: Boolean) = when (tint) {
            WineTint.RED ->
                if (isDark) BackdropPalette(0xFF321C25, 0xFF963338, 0xFFF3B4A1, 0xFF661A2C, 0.77f)
                else BackdropPalette(if (square) 0xFFDCC4C1 else 0xFFD7BFBB, 0xFFB45B50, 0xFFFFF4EA, 0xFFB97977, 0.53f)
            WineTint.WHITE ->
                if (isDark) BackdropPalette(0xFF383732, 0xFFB9AE76, 0xFFF9F8D4, 0xFF70663A, 0.63f)
                else BackdropPalette(if (square) 0xFFE3E3CE else 0xFFE0E1CE, 0xFFD8C780, 0xFFFFFFF6, 0xFFC7C594, 0.81f)
            WineTint.ROSE ->
                if (isDark) BackdropPalette(0xFF422724, 0xFFC37557, 0xFFFBD7B6, 0xFF85432D, 0.63f)
                else BackdropPalette(if (square) 0xFFF1D8CE else 0xFFF0D7CA, 0xFFED9874, 0xFFFFFCF0, 0xFFE6A184, 0.67f)
            else ->
                if (isDark) BackdropPalette(0xFF3E342A, 0xFFD7AD6C, 0xFFFFF0C8, 0xFF65492E, 0.63f)
                else BackdropPalette(0xFFE9DFD0, 0xFFF2C583, 0xFFFFFDF1, 0xFFE9C99C, 0.67f)
        }
    }
}

@Preview
@Composable
private fun HomeWineBackdropPreview() = PreviewSurface {
    Row(Modifier.height(170.dp)) {
        for (tint in WineTint.entries) HomeWineBackdrop(tint, Modifier.width(80.dp), square = true)
    }
}
