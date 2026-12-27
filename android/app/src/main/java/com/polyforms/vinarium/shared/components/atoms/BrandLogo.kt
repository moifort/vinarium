package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.R
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The tilted glass of the app's icon, settling in once. The system's animation switch stills it. */
@Composable
fun BrandLogo(modifier: Modifier = Modifier, height: Dp = 100.dp) {
    val isStill = LocalInspectionMode.current
    val entrance = remember { Animatable(if (isStill) 1f else 0f) }
    LaunchedEffect(Unit) { entrance.animateTo(1f, spring(dampingRatio = 0.7f, stiffness = 110f)) }
    Image(
        painterResource(if (Vinarium.colors.isDark) R.drawable.brand_glass_dark else R.drawable.brand_glass),
        "Vinarium",
        modifier.height(height).graphicsLayer {
            alpha = entrance.value.coerceIn(0f, 1f)
            scaleX = 0.85f + 0.15f * entrance.value
            scaleY = scaleX
            transformOrigin = TransformOrigin(0.5f, 1f)
        },
    )
}

@Preview
@Composable
private fun BrandLogoPreview() = PreviewSurface { BrandLogo(Modifier.padding(40.dp)) }
