package com.polyforms.vinarium.shared.platform

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * A page under a large title, as `.navigationBarTitleDisplayMode(.large)`: the title scrolls away with
 * the page and comes back small in the bar, whose buttons stay.
 */
@Composable
fun LargeTitlePage(
    title: String,
    subtitle: String? = null,
    ground: Color = Vinarium.colors.groupedBackground,
    leading: @Composable () -> Unit = {},
    trailing: @Composable RowScope.() -> Unit = {},
    onRefresh: (suspend () -> Unit)? = null,
    state: LazyListState = rememberLazyListState(),
    content: LazyListScope.() -> Unit,
) {
    val density = LocalDensity.current
    // How much of the large title has gone under the bar.
    val gone by remember(density) {
        derivedStateOf {
            if (state.firstVisibleItemIndex > 0) 1f else (state.firstVisibleItemScrollOffset / with(density) { 44.dp.toPx() }).coerceIn(0f, 1f)
        }
    }
    val bar = WindowInsets.statusBars.asPaddingValues().calculateTopPadding() + 56.dp
    Box(Modifier.fillMaxSize().background(ground)) {
        PullToRefreshSurface(onRefresh) {
            LazyColumn(Modifier.fillMaxSize(), state, contentPadding = PaddingValues(top = bar, bottom = TabBarClearance)) {
                item(key = "large-title") {
                    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(top = 4.dp, bottom = 8.dp)) {
                        Text(title, Modifier.semantics { heading() }, style = Vinarium.type.largeTitle, color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        if (subtitle != null) Text(subtitle, style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel)
                    }
                }
                content()
            }
        }
        Box(Modifier.fillMaxWidth().height(bar + 16.dp).graphicsLayer { alpha = gone }.background(Brush.verticalGradient(0.7f to ground.copy(alpha = 0.94f), 1f to ground.copy(alpha = 0f))))
        ScreenBar(title, titleAlpha = { ((gone - 0.6f) / 0.4f).coerceIn(0f, 1f) }, leading = leading, trailing = trailing)
    }
}

/** What a page leaves free at its end: the floating tab bar rests over it. */
val TabBarClearance: Dp
    @Composable get() = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 96.dp

/** `LoadingStateView`: a spinner and a short caption, centred. */
@Composable
fun LoadingState(modifier: Modifier = Modifier, label: String = L("Chargement...")) {
    Column(modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically), horizontalAlignment = Alignment.CenterHorizontally) {
        CircularProgressIndicator(Modifier.size(22.dp), color = Vinarium.colors.secondaryLabel, strokeWidth = 2.5.dp)
        Text(label, style = Vinarium.type.body, color = Vinarium.colors.secondaryLabel)
    }
}

/** Asks for the next page as it appears. */
@Composable
fun LoadMoreRow(label: String, onLoadMore: suspend () -> Unit) {
    LaunchedEffect(Unit) { onLoadMore() }
    Box(Modifier.fillMaxWidth().padding(vertical = 14.dp), contentAlignment = Alignment.Center) {
        CircularProgressIndicator(Modifier.size(22.dp).semantics { contentDescription = label }, color = Vinarium.colors.secondaryLabel, strokeWidth = 2.5.dp)
    }
}

@Preview
@Composable
private fun LargeTitlePagePreview() = PreviewSurface {
    LargeTitlePage("Alcools", "Tous vos vins ajoutés") { item { LoadingState(Modifier.fillParentMaxHeight(0.6f)) } }
}
