package com.polyforms.vinarium.shared.shell

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.res.colorResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.tooling.preview.Preview
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.R
import com.polyforms.vinarium.shared.components.molecules.WineLabel
import com.polyforms.vinarium.shared.components.organisms.WineSurface
import com.polyforms.vinarium.shared.platform.blocksTouches
import java.time.LocalDate
import kotlinx.coroutines.launch

/** Long enough for the wine to be seen moving: a quick launch query must not cut the opening. */
const val CURTAIN_HOLD_MS = 2_400L

/** How long the label and the wine take to dissolve into the screen behind. */
const val CURTAIN_REVEAL_MS = 800

/**
 * The opening of the app: a wine label in the middle, Vinarium dressed as a château with this year
 * for its vintage, and behind it red wine seen from very close, folding slowly. The label holds
 * still: all the movement is the wine's. `isRevealing` dissolves both into the screen already laid
 * out underneath.
 */
@Composable
fun LaunchCurtain(isRevealing: Boolean = false) {
    val isInspected = LocalInspectionMode.current
    val veil by animateFloatAsState(if (isRevealing) 0f else 1f, tween(CURTAIN_REVEAL_MS), label = "curtain")
    val label = remember { Animatable(if (isInspected) 1f else 0f) }
    val wine = remember { Animatable(if (isInspected) 1f else 0f) }
    LaunchedEffect(Unit) {
        launch { label.animateTo(1f, tween(350)) }
        // The system's splash is the bare charcoal: the wine fades in over it rather than popping.
        launch { wine.animateTo(1f, tween(800)) }
    }
    Box(
        Modifier.fillMaxSize().graphicsLayer { alpha = veil }.background(colorResource(R.color.launch_background))
            .blocksTouches(!isRevealing).clearAndSetSemantics { if (!isRevealing) contentDescription = "Vinarium" },
        contentAlignment = Alignment.Center,
    ) {
        WineSurface(Modifier.fillMaxSize().graphicsLayer { alpha = wine.value })
        Box(Modifier.graphicsLayer { alpha = label.value }) { WineLabel(LocalDate.now().year) }
    }
}

@Preview
@Composable
private fun LaunchCurtainPreview() = PreviewSurface { LaunchCurtain() }
