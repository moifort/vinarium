package com.polyforms.vinarium.shared.platform

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Vinarium
import kotlin.math.floor

/**
 * Whether a bar that scrolls away is called: shown at the top of the page, sent away while the reader
 * scrolls down, called back by scrolling up (`ScrollAwayBar.swift`).
 */
@Stable
class ScrollBarState(isCalled: Boolean = true) {
    var isCalled by mutableStateOf(isCalled)
        private set

    /**
     * Follows the scroll, in dp: at the very top the bar shows; scrolling down sends it away, scrolling
     * up calls it back once past [floor], below which it would land over what heads the page.
     */
    fun follow(old: Float, offset: Float, floor: Float = 0f) {
        if (offset <= 6) isCalled = true
        else if (offset > old + 4) isCalled = false
        else if (offset < old - 4 && offset > floor) isCalled = true
    }
}

/** The height the bar takes at the top of the page, under the status bar. */
val ScrollAwayBarHeight = 54.dp

/** The page's name on the left and its round buttons on the right, over the page with no ground of its own. */
@Composable
fun ScrollAwayBar(title: String, isCalled: Boolean, modifier: Modifier = Modifier, trailing: @Composable RowScope.() -> Unit) {
    val opacity = animateFloatAsState(if (isCalled) 1f else 0f, tween(250), label = "scrollAway")
    Row(
        modifier.fillMaxWidth().statusBarsPadding().height(ScrollAwayBarHeight).padding(horizontal = 16.dp).graphicsLayer { alpha = opacity.value }
            .then(if (isCalled) Modifier else Modifier.clearAndSetSemantics {}),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Text(title, Modifier.weight(1f).semantics { heading() }, style = Vinarium.type.title2, color = Vinarium.colors.label, maxLines = 1)
        // Sent away, its buttons leave the page under them to the finger.
        if (isCalled || opacity.value > 0f) trailing()
    }
}

@Preview(showBackground = true)
@Composable
private fun ScrollAwayBarPreview() = PreviewSurface { ScrollAwayBar("Accueil", true) { ToolbarIconButton("Réglages", "gearshape") {} } }
