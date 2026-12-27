package com.polyforms.vinarium.features.cellar

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.cellar.components.pages.JournalAction
import com.polyforms.vinarium.features.cellar.components.pages.JournalContent
import com.polyforms.vinarium.features.cellar.components.pages.JournalPage
import com.polyforms.vinarium.features.wines.WineDetailCache
import com.polyforms.vinarium.features.wines.WineDetailScreen
import com.polyforms.vinarium.features.wines.WinePreview
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.platform.NavigationStack
import com.polyforms.vinarium.shared.platform.Navigator
import com.polyforms.vinarium.shared.platform.ReloadOnChange
import kotlinx.coroutines.launch

/**
 * The journal in its sheet, two thirds of the screen high until it is scrolled or a wine opens. A
 * household's only cellar reads the whole journal: older movements never recorded their cellar, and a
 * filter would hide them.
 */
@Composable
fun JournalScreen(/** The cellar it was opened from; null for all of them. */ cellar: CellarSummary?, isOnlyCellar: Boolean, onClose: () -> Unit) {
    val model = remember { JournalViewModel(if (isOnlyCellar) null else cellar?.id) }
    val navigator = remember { Navigator() }
    val list = rememberLazyListState()
    val scope = rememberCoroutineScope()
    var filter by remember { mutableStateOf(JournalFilter.ALL) }
    // Pages in a row that brought nothing the filter keeps: past two, the next one is asked by hand.
    var fruitless by remember { mutableIntStateOf(0) }
    var isTall by remember { mutableStateOf(false) }
    if (navigator.depth > 0 || list.firstVisibleItemIndex > 0 || list.firstVisibleItemScrollOffset > 0) isTall = true
    val height by animateFloatAsState(if (isTall) 1f else 0.64f, Motion.smooth(), label = "height")
    LaunchedEffect(Unit) { model.reload() }
    Box(Modifier.fillMaxWidth().fillMaxHeight(height)) {
        NavigationStack(navigator) {
            ReloadOnChange { model.reload() }
            val content = JournalContent(
                cellar?.displayName ?: L("Toutes les caves"), model.visibleDays(filter), filter, model.isLoading || !model.isLoaded, model.hasFailed,
                hasMovements = model.days.isNotEmpty(), hasMore = model.cursor != null, waitsForMore = fruitless >= 2, cellarID = cellar?.id,
            )
            JournalPage(content, list, { fruitless = 0; model.reload() }) { action ->
                when (action) {
                    is JournalAction.Filter -> {
                        filter = action.filter
                        fruitless = 0
                        scope.launch { list.scrollToItem(0) }
                    }
                    is JournalAction.Open -> {
                        WineDetailCache.prefetch(action.event.wineID)
                        navigator.push { WineDetailScreen(action.event.wineID, WinePreview.of(action.event), title = "${action.event.place.text} · ${action.event.time}") }
                    }
                    // A page is shared by the three filters: changing one never stops it.
                    JournalAction.More -> scope.launch {
                        val (asked, shown) = filter to model.visibleDays(filter).size
                        model.more()
                        if (asked == filter) fruitless = if (model.visibleDays(filter).size == shown) fruitless + 1 else 0
                    }
                    JournalAction.ResumeMore -> fruitless = 0
                    JournalAction.Retry -> scope.launch { model.retry() }
                    JournalAction.Close -> onClose()
                }
            }
        }
    }
}
