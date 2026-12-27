package com.polyforms.vinarium.shared.platform

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** An inline navigation bar: its leading button, the title centred, the trailing buttons. */
@Composable
fun ScreenBar(title: String, titleAlpha: () -> Float = { 1f }, leading: @Composable () -> Unit = {}, trailing: @Composable RowScope.() -> Unit = {}) {
    Box(Modifier.fillMaxWidth().statusBarsPadding().height(56.dp).padding(horizontal = 16.dp)) {
        Box(Modifier.align(Alignment.CenterStart)) { leading() }
        Text(
            title,
            Modifier.align(Alignment.Center).padding(horizontal = 56.dp).graphicsLayer { alpha = titleAlpha() }.semantics { heading() },
            style = Vinarium.type.headline,
            color = Vinarium.colors.label,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        Row(Modifier.align(Alignment.CenterEnd), horizontalArrangement = Arrangement.spacedBy(8.dp), content = trailing)
    }
}

@Preview
@Composable
private fun ScreenBarPreview() = PreviewSurface {
    ScreenBar("Dimensions", leading = { ToolbarIconButton("Retour", "chevron.left") {} })
}
