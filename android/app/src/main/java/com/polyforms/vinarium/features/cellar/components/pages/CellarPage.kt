package com.polyforms.vinarium.features.cellar.components.pages

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsTopHeight
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyItemScope
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyHorizontalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveRails
import com.polyforms.vinarium.features.cellar.CaveSearch
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.SlotTarget
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.cellar.components.organisms.CaveFoundCard
import com.polyforms.vinarium.features.cellar.components.organisms.CaveFreeSlotCard
import com.polyforms.vinarium.features.cellar.components.organisms.CaveRail
import com.polyforms.vinarium.features.cellar.components.organisms.CaveRailCard
import com.polyforms.vinarium.features.cellar.components.organisms.CaveReserveMap
import com.polyforms.vinarium.features.cellar.components.organisms.CaveRowTab
import com.polyforms.vinarium.features.cellar.components.organisms.CaveSearchBar
import com.polyforms.vinarium.features.cellar.components.organisms.CaveToolsLine
import com.polyforms.vinarium.features.cellar.components.organisms.CellarStrip
import com.polyforms.vinarium.features.scan.components.organisms.ScanLabelButton
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import com.polyforms.vinarium.shared.platform.LoadMoreRow
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.TabBarClearance
import kotlinx.coroutines.delay

/** What the cave tab shows. */
@Immutable
data class CaveContent(
    /** The household's cellars, in its order. */
    val cellars: List<CellarSummary> = emptyList(),
    /** The cellar shown; null for all of them. */
    val selectedID: String? = null,
    val search: CaveSearch = CaveSearch(),
    /** The bottles step aside and only the free slots stay; it gives way to a search and comes back after it. */
    val freeOnly: Boolean = false,
    val rails: CaveRails = CaveRails(),
    val isEmpty: Boolean = true,
    val isLoading: Boolean = false,
    val loadFailed: Boolean = false,
    /** The cellar shown comes after the previous one in the strip: which side it slides in from. */
    val movesForward: Boolean = true,
    val hasMore: Boolean = false,
    val loadMoreFailed: Boolean = false,
    /** The slot a bottle just landed in, scrolled to and outlined for a moment. */
    val landed: CaveLanding? = null,
) {
    val shown: CellarSummary? get() = cellars.singleOrNull() ?: cellars.firstOrNull { it.id == selectedID }
}

/** `position` as the server writes it, "A2". */
data class CaveLanding(val cellarID: String, val position: String, val message: String)

sealed interface CaveAction {
    data class Select(val cellarID: String?) : CaveAction
    data class Find(val search: CaveSearch) : CaveAction
    data class ShowFreeOnly(val freeOnly: Boolean) : CaveAction

    /** A bottle's page: a card's first bottle, or one picked on a reserve's map. */
    data class OpenWine(val bottleID: String) : CaveAction
    data class TakeOut(val bottleID: String) : CaveAction
    data class Prefetch(val key: String) : CaveAction
    data object LoadMore : CaveAction
    data object ShowJournal : CaveAction
    data class OpenFreeSlot(val target: SlotTarget) : CaveAction

    /** The search field is used: what it finds needs every bottle. */
    data object StartSearch : CaveAction

    /** The empty cellar's button: the bottle scanned goes there. */
    data class Scan(val cellar: CellarSummary) : CaveAction
}

private val foundSpacing = 13.dp

/**
 * The cave, by cellar or all of them at once: a rail per row of the cellar shown, a rail per kind in a
 * cellar without slots, a rail per cellar across them all. A search leaves the rails for a grid of two
 * columns, a card per wine found; a large reserve's line unfolds its card across the grid
 * (`CellarPage.swift`).
 */
@Composable
fun CellarPage(content: CaveContent, modifier: Modifier = Modifier, onRefresh: (suspend () -> Unit)? = null, startsSearching: Boolean = false, onAction: (CaveAction) -> Unit) {
    val (cellars, rails, search) = Triple(content.cellars, content.rails, content.search)
    val shown = content.shown
    val list = rememberLazyListState()
    val focus = LocalFocusManager.current
    var isFocused by remember { mutableStateOf(startsSearching) }
    var unfolded by remember(search, content.selectedID) { mutableStateOf<CaveRails.Unfolded?>(null) }
    val found = remember(rails.results, unfolded) { rails.results?.let { CaveRails.foundRows(it, unfolded) } }
    val isStill = LocalInspectionMode.current || reduceMotion()

    // Each cellar is a page of its own: its rails come in together, from the side the strip has it on.
    // The effect is never behind a condition: one that leaves mid-way would leave the rails invisible.
    val seen = remember { arrayOf(content.selectedID) }
    val arrival = remember(content.selectedID) { Animatable(if (isStill || seen[0] == content.selectedID) 1f else 0f) }
    LaunchedEffect(arrival) {
        seen[0] = content.selectedID
        arrival.animateTo(1f, Motion.smooth())
    }
    val slides = Modifier.graphicsLayer {
        val left = 1 - arrival.value
        translationX = size.width * 0.3f * left * if (content.movesForward) 1 else -1
        alpha = arrival.value.coerceIn(0f, 1f)
    }
    // Reading the bottles puts the keyboard away.
    LaunchedEffect(list) { snapshotFlow { list.isScrollInProgress }.collect { if (it && isFocused) focus.clearFocus() } }
    val landed = content.landed
    LaunchedEffect(landed) {
        val index = landed?.let { landingIndex(it, content, found) } ?: return@LaunchedEffect
        val height = list.layoutInfo.viewportSize.height
        list.animateScrollToItem(index, -height / 3)
    }

    Box(modifier.fillMaxSize().background(Vinarium.colors.background)) {
        PullToRefreshSurface(onRefresh) {
            BoxWithConstraints {
                val width = maxWidth
                val top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
                LazyColumn(Modifier.fillMaxSize(), list, PaddingValues(top = top, bottom = TabBarClearance)) {
                    item("header") { Header(shown?.displayName ?: L("Caves")) { onAction(CaveAction.ShowJournal) } }
                    // A household's only cellar is the title already.
                    if (cellars.size > 1) item("strip") { CellarStrip(cellars, content.selectedID, Modifier.padding(bottom = 7.dp)) { onAction(CaveAction.Select(it)) } }
                    item("search") {
                        CaveSearchBar(
                            L(if (shown?.isOpen == true) "Vin, domaine" else if (shown != null) "Vin, domaine ou place (A1)" else "Vin, domaine, cave"),
                            search, isFocused, {
                                isFocused = it
                                if (it) onAction(CaveAction.StartSearch)
                            },
                            Modifier.padding(bottom = if (search.isActive || isFocused) 12.dp else 7.dp), rails.offer, CaveRails.rowCount(shown?.let(::listOf) ?: cellars),
                        ) { onAction(CaveAction.Find(it)) }
                    }
                    if (!search.isActive && !isFocused) item("tools") {
                        // The gap the line leaves to the bottles.
                        if (rails.freeSlots == CaveRails.FreeSlots.Uncounted) Spacer(Modifier.height(10.dp))
                        else CaveToolsLine(rails.freeSlots, content.freeOnly, Modifier.padding(start = 20.dp, end = 20.dp, bottom = 8.dp)) { onAction(CaveAction.ShowFreeOnly(it)) }
                    }
                    when {
                        content.isEmpty && content.isLoading -> item("progress") { LateProgress() }
                        // Pull to try again, or choose another cellar without leaving the tab.
                        content.isEmpty && content.loadFailed -> Unit
                        content.isEmpty -> item("empty") { if (shown == null) Unavailable("cabinet.fill", L("Cave vide"), L("Ajoutez des bouteilles via le scanner"), 60.dp) else EmptyCellar(shown) { onAction(CaveAction.Scan(shown)) } }
                        // What is not loaded yet may still hold it.
                        search.isActive && rails.isEmpty -> if (!content.hasMore) item("nothing") { Unavailable("magnifyingglass", L("Aucune bouteille"), L("Retirer une étiquette ou changer le texte."), 40.dp) }
                        found != null -> foundRows(found, width, landed, slides, content.hasMore, onAction) { unfolded = it }
                        else -> rails(rails, content, slides, onAction)
                    }
                    if (content.hasMore && !content.loadMoreFailed && !content.isEmpty) item("more") { LoadMoreRow(L("Chargement de plus de vins")) { onAction(CaveAction.LoadMore) } }
                }
            }
        }
        // The bottles pass under the clock.
        Box(Modifier.fillMaxWidth().windowInsetsTopHeight(WindowInsets.statusBars).background(Vinarium.colors.background.copy(alpha = 0.92f)))
        LandedNote(landed?.message, Modifier.align(Alignment.BottomCenter).padding(start = 20.dp, end = 20.dp, bottom = TabBarClearance))
    }
}

/** Where the list shows the slot a bottle landed in: after the header, the strip, the search and its line. */
private fun landingIndex(landed: CaveLanding, content: CaveContent, found: List<CaveRails.FoundRow>?): Int? {
    val rails = content.rails
    val before = (if (content.cellars.size > 1) 3 else 2) + if (content.search.isActive) 0 else 1
    if (found != null) return found.indexOfFirst { row -> row.cards.any { it.holds(landed.position, landed.cellarID) } }.takeIf { it >= 0 }?.plus(before)
    val row = rails.rows.indexOfFirst { row -> row.entries.any { it.holds(landed.position) } }
    if (row >= 0) return before + row + if (rails.cases == null) 0 else 1
    return rails.cellars.indexOfFirst { it.cellar.id == landed.cellarID }.takeIf { it >= 0 }?.plus(before)
}

@Composable
private fun Header(title: String, onJournal: () -> Unit) {
    val name = L("Journal de la cave")
    Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 20.dp, top = 6.dp, bottom = 7.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        val style = Vinarium.type.largeTitle
        Box(Modifier.weight(1f).heightIn(min = 44.dp), contentAlignment = Alignment.CenterStart) {
            BasicText(
                title, Modifier.semantics { heading() }, style = style.copy(color = Vinarium.colors.label), maxLines = 1, overflow = TextOverflow.Ellipsis,
                autoSize = TextAutoSize.StepBased(style.fontSize * 0.7f, style.fontSize),
            )
        }
        Box(Modifier.size(44.dp).clip(CircleShape).background(Vinarium.colors.secondaryFill).clickable(role = Role.Button, onClick = onJournal).semantics { contentDescription = name }, contentAlignment = Alignment.Center) {
            Icon(Symbol("clock.arrow.circlepath"), null, Modifier.size(24.dp), tint = Vinarium.colors.label)
        }
    }
}

private fun LazyListScope.foundRows(
    rows: List<CaveRails.FoundRow>, width: Dp, landed: CaveLanding?, slides: Modifier, hasMore: Boolean,
    onAction: (CaveAction) -> Unit, onUnfold: (CaveRails.Unfolded?) -> Unit,
) = items(rows, key = { "found-${it.cards[0].id}" }) { row ->
    Row(Modifier.animateItem().then(slides).padding(start = 20.dp, end = 20.dp, bottom = foundSpacing), Arrangement.spacedBy(foundSpacing)) {
        for (found in row.cards) key(found.id) {
            val card = (found.content as? CaveRails.Content.Bottle)?.card
            if (hasMore && card != null) LaunchedEffect(card.id) { onAction(CaveAction.Prefetch(card.id)) }
            if (row.reserve != null && card != null) CaveReserveMap(card, row.reserve, width - 40.dp, onFold = { onUnfold(null) }) { onAction(CaveAction.OpenWine(it)) }
            else CaveFoundCard(
                found, (width - 40.dp - foundSpacing) / 2, Modifier.outlined(landed != null && found.holds(landed.position, landed.cellarID)),
                onUnfold = { onUnfold(CaveRails.Unfolded(found.id, it)) }, onTakeOut = { onAction(CaveAction.TakeOut(it)) },
                onFill = { onAction(CaveAction.OpenFreeSlot(it)) },
            ) { onAction(CaveAction.OpenWine(it)) }
        }
    }
}

private fun LazyListScope.rails(rails: CaveRails, content: CaveContent, slides: Modifier, onAction: (CaveAction) -> Unit) {
    // A rail keeps where it was scrolled as long as its cellar is on screen.
    val scope = content.selectedID.orEmpty()
    rails.cases?.let { cases -> item("$scope-cases") { TitledRail(L("Caisses"), cases, slides, content.hasMore, onAction) } }
    items(rails.kinds, key = { "$scope-kind-${it.id}" }) { TitledRail(it.label, it, slides, content.hasMore, onAction) }
    val spacing = if (rails.rows.any { it.twoLines }) 22.dp else 19.dp
    itemsIndexed(rails.rows, key = { _, row -> "$scope-row-${row.id}" }) { index, row ->
        Box(Modifier.animateItem().then(slides).padding(top = if (index == 0) 10.dp else 0.dp, bottom = spacing)) {
            Rail(row.entries, row.twoLines, 14.dp, content.landed, content.hasMore, onAction)
            CaveRowTab(row.label, Modifier.offset(y = (-10).dp))
        }
    }
    items(rails.cellars, key = { "$scope-cellar-${it.cellar.id}" }) { rail ->
        Column(Modifier.animateItem().then(slides).padding(top = if (rail === rails.cellars[0]) 2.dp else 0.dp, bottom = 20.dp), Arrangement.spacedBy(9.dp)) {
            Row(Modifier.padding(horizontal = 20.dp).plainClickable { onAction(CaveAction.Select(rail.cellar.id)) }.semantics { heading() }, Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
                RailTitle(rail.cellar.displayName, Modifier.weight(1f, fill = false))
                Icon(Symbol("chevron.right"), null, Modifier.size(16.dp), tint = Vinarium.colors.secondaryLabel)
            }
            if (rail.note != null) Text(rail.note.text, Modifier.padding(horizontal = 20.dp), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel)
            else Rail(rail.entries, rail.twoLines, 20.dp, content.landed?.takeIf { it.cellarID == rail.cellar.id }, content.hasMore, onAction)
        }
    }
}

@Composable
private fun RailTitle(title: String, modifier: Modifier = Modifier) =
    Text(title, modifier, style = Vinarium.type.title3.copy(fontWeight = FontWeight.Bold, letterSpacing = (-0.4).sp), color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)

@Composable
private fun LazyItemScope.TitledRail(title: String, rail: CaveRails.Row, slides: Modifier, hasMore: Boolean, onAction: (CaveAction) -> Unit) =
    Column(Modifier.animateItem().then(slides).padding(top = 2.dp, bottom = 20.dp), Arrangement.spacedBy(9.dp)) {
        RailTitle(title, Modifier.padding(horizontal = 20.dp).semantics { heading() })
        Rail(rail.entries, rail.twoLines, 20.dp, null, hasMore, onAction)
    }

@Composable
private fun Rail(entries: List<CaveRails.Entry>, twoLines: Boolean, leading: Dp, landed: CaveLanding?, hasMore: Boolean, onAction: (CaveAction) -> Unit) {
    val padding = PaddingValues(start = leading, end = 20.dp)
    val index = landed?.let { entries.indexOfFirst { entry -> entry.holds(it.position) } } ?: -1
    val spacing = Arrangement.spacedBy(10.dp)
    if (twoLines) {
        val state = rememberLazyGridState()
        LaunchedEffect(index) { if (index >= 0) state.animateScrollToItem(index, -160) }
        LazyHorizontalGrid(GridCells.Fixed(2), Modifier.fillMaxWidth().height(CaveRail.height * 2 + 7.dp), state, padding, horizontalArrangement = spacing, verticalArrangement = Arrangement.spacedBy(7.dp)) {
            items(entries, key = { it.id }) { RailCard(it, landed, hasMore, Modifier.animateItem(), onAction) }
        }
    } else {
        val state = rememberLazyListState()
        LaunchedEffect(index) { if (index >= 0) state.animateScrollToItem(index, -160) }
        LazyRow(Modifier.fillMaxWidth().height(CaveRail.height), state, padding, horizontalArrangement = spacing) {
            items(entries, key = { it.id }) { RailCard(it, landed, hasMore, Modifier.animateItem(), onAction) }
        }
    }
}

@Composable
private fun RailCard(entry: CaveRails.Entry, landed: CaveLanding?, hasMore: Boolean, modifier: Modifier, onAction: (CaveAction) -> Unit) {
    val place = modifier.outlined(landed != null && entry.holds(landed.position))
    when (val content = entry.content) {
        is CaveRails.Content.Bottle -> {
            if (hasMore) LaunchedEffect(content.card.id) { onAction(CaveAction.Prefetch(content.card.id)) }
            CaveRailCard(content.card, entry.position, place, entry.count, entry.isCase, onTakeOut = { onAction(CaveAction.TakeOut(content.bottleID)) }) { onAction(CaveAction.OpenWine(content.bottleID)) }
        }
        is CaveRails.Content.Free -> CaveFreeSlotCard(entry.position, if (entry.slots.size > 1) entry.position.orEmpty() else content.target.label, place) { onAction(CaveAction.OpenFreeSlot(content.target)) }
    }
}

/** Around the slot a bottle just landed in, for a moment. */
@Composable
private fun Modifier.outlined(isLanded: Boolean): Modifier {
    val alpha by animateFloatAsState(if (isLanded) 1f else 0f, Motion.smooth(), label = "landed")
    return if (alpha == 0f) this else border(2.5.dp, Vinarium.colors.accent.copy(alpha = alpha), RoundedCornerShape(16.dp))
}

@Composable
private fun LandedNote(message: String?, modifier: Modifier) {
    var last by remember { mutableStateOf("") }
    if (message != null) last = message
    AnimatedVisibility(message != null, modifier, enter = slideInVertically { it } + fadeIn(), exit = slideOutVertically { it } + fadeOut()) {
        Text(
            last, Modifier.semantics { liveRegion = LiveRegionMode.Polite }.shadow(8.dp, CircleShape).background(Vinarium.colors.secondaryBackground, CircleShape).padding(horizontal = 20.dp, vertical = 13.dp),
            style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.Medium), color = Vinarium.colors.label, textAlign = TextAlign.Center,
        )
    }
}

/** A wait that shows only once it lasts. */
@Composable
private fun LateProgress() {
    var isLate by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        delay(300)
        isLate = true
    }
    Box(Modifier.fillMaxWidth().padding(top = 100.dp).height(24.dp), contentAlignment = Alignment.Center) {
        if (isLate) CircularProgressIndicator(Modifier.size(22.dp), color = Vinarium.colors.secondaryLabel, strokeWidth = 2.5.dp)
    }
}

@Composable
private fun Unavailable(symbol: String, title: String, message: String, top: Dp) = Column(Modifier.fillMaxWidth().padding(start = 36.dp, end = 36.dp, top = top), horizontalAlignment = Alignment.CenterHorizontally) {
    Icon(Symbol(symbol), null, Modifier.size(52.dp), tint = Vinarium.colors.secondaryLabel)
    Text(title, Modifier.padding(top = 14.dp), style = Vinarium.type.title2.copy(fontWeight = FontWeight.Bold), color = Vinarium.colors.label, textAlign = TextAlign.Center)
    Text(message, Modifier.padding(top = 6.dp), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center)
}

@Composable
private fun EmptyCellar(cellar: CellarSummary, onScan: () -> Unit) = Column(horizontalAlignment = Alignment.CenterHorizontally) {
    Unavailable(cellar.filledSymbol, L("Cave vide"), L("La bouteille ira dans %@.", cellar.displayName), 90.dp)
    ScanLabelButton(Modifier.padding(start = 32.dp, end = 32.dp, top = 26.dp), onScan)
}

@Preview
@Composable
private fun CellarPagePreview() = PreviewSurface { CellarPage(CellarFixtures.cave(), onAction = {}) }

@Preview
@Composable
private fun CellarPageSearchPreview() = PreviewSurface(dark = true) { CellarPage(CellarFixtures.cave("bas", CaveSearch(text = "pavillon")), onAction = {}) }
