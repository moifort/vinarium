package com.polyforms.vinarium.features.dashboard.components.molecules

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.components.organisms.ellipticalGradient
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The purple haze at the top of an empty cellar's home, around its turning bottle. */
@Composable
fun HomeAmbience(modifier: Modifier = Modifier) {
    val opacity = if (Vinarium.colors.isDark) 1f else 0.8f
    Canvas(modifier.clearAndSetSemantics {}) {
        fun tint(red: Float, green: Float, blue: Float, alpha: Float) = Color(red, green, blue, alpha * opacity)
        fun glow(color: Color, x: Float, y: Float, reach: Float) =
            ellipticalGradient(listOf(0f to color, 1f to color.copy(alpha = 0f)), Offset(size.width * x, size.height * y), size.width * reach, size.height * reach)
        val ground = tint(0.31f, 0.05f, 0.2f, 0.5f)
        drawRect(Brush.verticalGradient(0f to ground, 0.85f to ground.copy(alpha = 0f)))
        glow(tint(0.48f, 0.09f, 0.29f, 0.78f), 0.3f, 0.3f, 0.5f)
        glow(tint(0.36f, 0.11f, 0.41f, 0.62f), 0.8f, 0.18f, 0.45f)
    }
}

@Preview(showBackground = true)
@Composable
private fun HomeAmbiencePreview() = PreviewSurface { HomeAmbience(Modifier.fillMaxWidth().height(400.dp)) }
