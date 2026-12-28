package com.polyforms.vinarium.features.dashboard.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

enum class HomeFigure { BOTTLES, READY, FAVORITES, VALUE }

/**
 * The four figures under the title, in a line with short hairlines between them, over the sky of the
 * wines' landscape. Each one opens what it counts (`HomeFigures.swift`).
 */
@Composable
fun HomeFigures(bottles: Int, ready: Int, favorites: Int, value: Double, modifier: Modifier = Modifier, onTapped: (HomeFigure) -> Unit) = Row(
    modifier.fillMaxWidth().padding(horizontal = 14.dp), verticalAlignment = Alignment.CenterVertically,
) {
    val ink = if (Vinarium.colors.isDark) Color.White else Color(0xFF172A3D)
    HomeFigure.entries.forEach { figure ->
        if (figure != HomeFigure.BOTTLES) Box(Modifier.size(0.7.dp, 31.dp).background(ink.copy(alpha = 0.17f)))
        val (text, label) = when (figure) {
            HomeFigure.BOTTLES -> "$bottles" to L("En cave")
            HomeFigure.READY -> "$ready" to L("À boire")
            HomeFigure.FAVORITES -> "$favorites" to L("Favoris")
            HomeFigure.VALUE -> Money.formatted(value, 0) to L("Valeur")
        }
        Figure(text, label, ink, Modifier.weight(1f)) { onTapped(figure) }
    }
}

@Composable
private fun Figure(value: String, label: String, ink: Color, modifier: Modifier, onTap: () -> Unit) = Column(
    modifier.plainClickable(onClick = onTap).padding(horizontal = 4.dp).semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally,
) {
    FittedText(value, TextStyle(ink, 24.5.sp, FontWeight.SemiBold, letterSpacing = (-1).sp, lineHeight = 29.sp, fontFeatureSettings = "tnum"))
    val sub = if (Vinarium.colors.isDark) Color(0xDEF4F7FF) else Color(0xFF445569)
    FittedText(label, TextStyle(sub, 14.sp, letterSpacing = (-0.25).sp, lineHeight = 17.sp), least = 0.8f)
}

@Preview
@Composable
private fun HomeFiguresPreview() = PreviewSurface { HomeFigures(18, 5, 4, 2434.0, Modifier.background(Color(0xFFBAC7E1)).padding(vertical = 16.dp)) {} }
