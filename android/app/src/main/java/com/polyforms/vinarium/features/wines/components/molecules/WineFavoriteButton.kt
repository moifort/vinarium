package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The heart of the page's bar: it fills with a bounce. */
@Composable
fun WineFavoriteButton(isFavorite: Boolean, onClick: () -> Unit) {
    val scale = remember { Animatable(1f) }
    var wasFavorite by remember { mutableStateOf(isFavorite) }
    LaunchedEffect(isFavorite) {
        if (isFavorite && !wasFavorite) {
            scale.animateTo(1.25f, tween(120))
            scale.animateTo(1f, Motion.bouncy())
        }
        wasFavorite = isFavorite
    }
    Box(
        Modifier.size(40.dp, 44.dp).semantics { selected = isFavorite }.clickable(role = Role.Button, onClick = onClick), contentAlignment = Alignment.Center,
    ) {
        Icon(
            Symbol(if (isFavorite) "heart.fill" else "heart"), L("Favori"),
            Modifier.size(22.dp).graphicsLayer {
                scaleX = scale.value
                scaleY = scale.value
            },
            tint = if (isFavorite) Color(0xFFFF4058) else Vinarium.colors.label,
        )
    }
}

@Preview
@Composable
private fun WineFavoriteButtonPreview() = PreviewSurface { WineFavoriteButton(true) {} }
