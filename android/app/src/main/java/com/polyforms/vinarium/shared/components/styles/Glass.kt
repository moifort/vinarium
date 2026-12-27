package com.polyforms.vinarium.shared.components.styles

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.dp

/** Liquid Glass as near as Compose draws it without a blur: a dense veil and a fine rim. */
@Composable
fun Modifier.glass(shape: Shape = CircleShape): Modifier {
    val isDark = Vinarium.colors.isDark
    return background(if (isDark) Color(0xCC2C2C2E) else Color(0xE6FFFFFF), shape)
        .border(0.5.dp, if (isDark) Color.White.copy(alpha = 0.12f) else Color.Black.copy(alpha = 0.06f), shape)
}
