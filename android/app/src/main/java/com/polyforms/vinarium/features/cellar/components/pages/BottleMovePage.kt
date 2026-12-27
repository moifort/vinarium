package com.polyforms.vinarium.features.cellar.components.pages

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.BottleMoveModel
import com.polyforms.vinarium.features.cellar.CaveRails
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.GridSlot
import com.polyforms.vinarium.features.cellar.LETTERED_ROWS
import com.polyforms.vinarium.features.cellar.MoveBottle
import com.polyforms.vinarium.features.cellar.MoveFlight
import com.polyforms.vinarium.features.cellar.MoveGrid
import com.polyforms.vinarium.features.cellar.MoveLayout
import com.polyforms.vinarium.features.cellar.MoveRoute
import com.polyforms.vinarium.features.cellar.components.organisms.CaveToolsLine
import com.polyforms.vinarium.features.cellar.components.organisms.CellarStrip
import com.polyforms.vinarium.features.cellar.components.organisms.MoveHeader
import com.polyforms.vinarium.features.cellar.components.organisms.MoveLooseShelf
import com.polyforms.vinarium.features.cellar.components.organisms.MoveRing
import com.polyforms.vinarium.features.cellar.components.organisms.MoveRowShelf
import com.polyforms.vinarium.features.cellar.components.organisms.MoveSkeleton
import com.polyforms.vinarium.features.cellar.components.organisms.MoveState
import com.polyforms.vinarium.features.cellar.components.organisms.MoveThumbnail
import com.polyforms.vinarium.features.cellar.components.organisms.MovingThumbnail
import com.polyforms.vinarium.features.cellar.components.organisms.OpenCellarCard
import com.polyforms.vinarium.features.cellar.components.organisms.cellSize
import com.polyforms.vinarium.features.cellar.components.organisms.pressed
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.molecules.EmptyState
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.blocksTouches
import kotlin.math.PI
import kotlin.math.sin

/** What the move's sheet shows. */
@Immutable
data class MoveContent(
    val cellars: List<CellarSummary>,
    /** The cellar shown, null until the household's are known. */
    val cellar: CellarSummary?,
    val route: MoveRoute,
    /** Null while it is read. */
    val grid: MoveGrid?,
    /** What the filter leaves of the grid. */
    val rows: List<MoveGrid.Row> = emptyList(),
    /** The bottles of a cellar without slots, by kind. */
    val kinds: List<MoveGrid.LooseKind> = emptyList(),
    /** The cases beside the slots, when one of their bottles can be moved. */
    val cases: List<MoveGrid.LooseWine> = emptyList(),
    val ringedBottleID: String? = null,
    /** The slot the cellar opens on. */
    val focus: GridSlot? = null,
    /** A free slot looks for its bottle, rather than a bottle for its place. */
    val isFilling: Boolean = false,
    /** That slot, when the cellar shown is its own. */
    val target: GridSlot? = null,
    /** The cellar shown keeps no slots and takes the bottle whole. */
    val canStore: Boolean = false,
    val state: MoveState = MoveState.Choosing,
    val flight: MoveFlight? = null,
    val taken: Taken? = null,
    val loadFailed: Boolean = false,
    val freeOnly: Boolean = false,
    val search: String = "",
    val isSearching: Boolean = false,
) {
    /** The slot chosen was taken meanwhile, by this bottle. */
    data class Taken(val slot: GridSlot, val title: String, val subtitle: String?)

    val isFiltered: Boolean get() = freeOnly || search.isNotEmpty()

    companion object {
        fun of(model: BottleMoveModel): MoveContent {
            val shown = model.shownCellar
            val grid = model.grid
            val isOpen = grid?.cellar?.isOpen == true
            val isFilling = model.target != null
            val focus = model.target ?: model.origin
            return MoveContent(
                model.cellars, shown, model.route, grid, model.rows,
                kinds = if (isOpen) grid.looseKinds(model.search) else emptyList(),
                cases = if (isFilling && !isOpen) grid?.looseWines(model.search).orEmpty() else emptyList(),
                model.ringedBottleID, focus?.slot?.takeIf { focus.cellarID == shown?.id }, isFilling,
                target = model.target?.slot?.takeIf { model.target.cellarID == shown?.id },
                canStore = model.phase == BottleMoveModel.Phase.Choosing && !isFilling && shown?.isOpen == true && model.origin?.cellarID != shown.id,
                state = when (model.phase) {
                    BottleMoveModel.Phase.Choosing, BottleMoveModel.Phase.Returning -> MoveState.Choosing
                    is BottleMoveModel.Phase.Moved -> MoveState.Undoable(model.undoDelay)
                    is BottleMoveModel.Phase.Writing, is BottleMoveModel.Phase.Finished -> MoveState.Writing
                },
                model.flight,
                taken = model.taken?.takeIf { it.to.cellarID == shown?.id }?.let { move -> if (move.to.slot == null || move.traded == null) null else Taken(move.to.slot, move.traded.look.title, move.traded.look.subtitle) },
                model.loadFailed, model.freeOnly, model.search, model.isSearching,
            )
        }
    }
}

sealed interface MoveAction {
    data class Show(val cellarID: String?) : MoveAction
    data class Tap(val slot: GridSlot) : MoveAction

    /** A bottle without a slot goes to the free one. */
    data class Take(val bottle: MoveBottle) : MoveAction

    /** The bottle goes into the cellar without slots. */
    data object Store : MoveAction
    data object Undo : MoveAction
    data object Exchange : MoveAction
    data object DismissTaken : MoveAction
    data class ShowFreeOnly(val freeOnly: Boolean) : MoveAction
    data class Search(val isSearching: Boolean) : MoveAction
    data class Find(val text: String) : MoveAction
    data object Scan : MoveAction
    data object Retry : MoveAction
    data object Close : MoveAction
}

/** The move's sheet and the journal's. */
val moveSheetGround: Color
    @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) Color(0xFF1C1C1E) else Color(0xFFF2F2F7)

/** Under the last row, and around the card of a cellar without slots, in dp. */
private const val BOTTOM = 10f
private const val CARD_GAP = 18f

/**
 * Moving a bottle, on one page: the cellar in small, slot by slot. A tap on a slot moves the bottle
 * there and it is over, a tap on another bottle trades their places. Opened from a free slot, it reads
 * the other way: a tap on a bottle puts it there (`BottleMovePage.swift`).
 */
@Composable
fun BottleMovePage(content: MoveContent, onAction: (MoveAction) -> Unit) = BoxWithConstraints(Modifier.fillMaxWidth().background(moveSheetGround)) {
    val isMoving = content.state != MoveState.Choosing
    val room = maxWidth.value
    val list = rememberLazyListState()
    val touch = LocalHapticFeedback.current
    LaunchedEffect(content.flight) { if (content.flight != null) touch.performHapticFeedback(HapticFeedbackType.Confirm) }
    // The rows shake their head: the slot was taken.
    val shake = remember { Animatable(1f) }
    val isStill = reduceMotion()
    LaunchedEffect(content.taken) {
        if (content.taken == null) return@LaunchedEffect
        touch.performHapticFeedback(HapticFeedbackType.Reject)
        if (isStill) return@LaunchedEffect
        shake.snapTo(0f)
        shake.animateTo(1f, tween(400, easing = LinearEasing))
    }
    Column(Modifier.fillMaxWidth().then(if (content.isSearching) Modifier.fillMaxHeight() else Modifier).navigationBarsPadding()) {
        MoveHeader(content.route, content.state, Modifier.padding(start = 20.dp, end = 20.dp, top = 18.dp, bottom = 10.dp), onUndo = { onAction(MoveAction.Undo) }) { onAction(MoveAction.Close) }
        if (content.cellars.size > 1) CellarStrip(content.cellars, content.cellar?.id, offersAll = false) { onAction(MoveAction.Show(it)) }
        Tools(content, isMoving, onAction)
        // The sheet is as tall as the cellar with nothing filtered: checking a box never moves its top edge.
        var resting by remember { mutableFloatStateOf(300f) }
        val whole = wholeHeight(content, room)
        if (!isMoving && whole != null) resting = whole
        Box(Modifier.fillMaxWidth().weight(1f, fill = false).height(if (content.isSearching) Dp.Infinity else resting.dp).graphicsLayer {
            translationX = -6 * density * sin(shake.value * 4 * PI).toFloat() * (1 - shake.value)
        }) {
            val (grid, cellar) = content.grid to content.cellar
            when {
                grid?.cellar?.isOpen == true -> Kinds(content, isMoving, onAction)
                grid != null -> Rows(content, grid, room, list, isMoving, onAction)
                // Nothing shows, and a pull tries again.
                content.loadFailed -> PullToRefreshSurface({ onAction(MoveAction.Retry) }) { Spacer(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) }
                cellar != null && !cellar.isOpen -> MoveSkeleton(minOf(cellar.rows, 8), cellar.cols, MoveLayout.of(room, cellar.cols))
                else -> LoadingState()
            }
            if (content.search.isNotEmpty() && grid != null && content.rows.isEmpty() && content.kinds.isEmpty() && content.cases.isEmpty())
                EmptyState("magnifyingglass", L("Aucun résultat"), L("Aucun résultat pour « %@ ».", content.search))
        }
    }
}

/** The cellar's height with nothing filtered, in dp; null while a cellar without slots is read. */
private fun wholeHeight(content: MoveContent, room: Float): Float? {
    val cellar = content.cellar ?: return null
    if (cellar.isOpen) {
        val kinds = (content.grid ?: return null).looseKinds().size
        return maxOf(170f, 4 + kinds * MoveLayout.shelf.shelfHeight + (if (content.canStore) 64 + CARD_GAP else 0f) + BOTTOM)
    }
    val layout = MoveLayout.of(room, cellar.cols)
    val cases = content.isFilling && content.grid?.loose?.isNotEmpty() == true
    return maxOf(170f, MoveLayout.TOP + minOf(cellar.rows, LETTERED_ROWS) * layout.pitch - (layout.pitch - layout.height - 8) + (if (cases) MoveLayout.shelf.shelfHeight else 0f) + BOTTOM)
}

/** The free slots alone, or the scan when the slot is already chosen; and the search. */
@Composable
private fun Tools(content: MoveContent, isMoving: Boolean, onAction: (MoveAction) -> Unit) {
    if (content.cellar?.isOpen == true && !content.isFilling) return Spacer(Modifier.height(10.dp))
    Row(Modifier.fillMaxWidth().heightIn(min = 44.dp).padding(horizontal = 20.dp).blocksTouches(isMoving), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        if (content.isSearching) {
            MoveSearchField(L(if (content.cellar?.isOpen == true) "Vin, domaine" else "Vin, domaine ou place (A1)"), content.search, { onAction(MoveAction.Find(it)) }) { onAction(MoveAction.Search(false)) }
            return@Row
        }
        if (content.isFilling) Row(Modifier.weight(1f).heightIn(min = 44.dp).plainClickable { onAction(MoveAction.Scan) }, Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Icon(Symbol("viewfinder"), null, Modifier.size(21.dp), tint = Vinarium.colors.label)
            Text(L("Scanner une étiquette"), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.label)
        } else {
            val free = content.grid?.freeCount
            CaveToolsLine(if (free == null) CaveRails.FreeSlots.Uncounted else if (free == 0) CaveRails.FreeSlots.Full else CaveRails.FreeSlots.Count(free), content.freeOnly, Modifier.weight(1f)) { onAction(MoveAction.ShowFreeOnly(it)) }
            if (free == null) Spacer(Modifier.weight(1f))
        }
        val name = L("Rechercher")
        Box(Modifier.size(44.dp).offset(x = 11.dp).plainClickable { onAction(MoveAction.Search(true)) }.semantics { contentDescription = name }, contentAlignment = Alignment.Center) {
            Icon(Symbol("magnifyingglass"), null, Modifier.size(24.dp), tint = Vinarium.colors.label)
        }
    }
}

/** The search capsule of the sheet, drawn as the cave's own. It opens with the keyboard, and its cross puts it away. */
@Composable
private fun MoveSearchField(prompt: String, text: String, onText: (String) -> Unit, onClose: () -> Unit) {
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    Row(Modifier.fillMaxWidth().heightIn(min = 44.dp).background(Vinarium.colors.secondaryFill, CircleShape).padding(start = 13.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        Icon(Symbol("magnifyingglass"), null, Modifier.size(22.dp), tint = Vinarium.colors.secondaryLabel)
        BasicTextField(
            text, onText, Modifier.weight(1f).focusRequester(focus).semantics { contentDescription = prompt }, textStyle = Vinarium.type.body.copy(color = Vinarium.colors.label), cursorBrush = SolidColor(Vinarium.colors.accent),
            singleLine = true, keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Search),
            decorationBox = { inner ->
                Box {
                    if (text.isEmpty()) Text(prompt, style = Vinarium.type.body, color = Vinarium.colors.tertiaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    inner()
                }
            },
        )
        IconButton(onClose, Modifier.size(44.dp)) { Icon(Symbol("xmark.circle.fill"), L("Fermer la recherche"), Modifier.size(20.dp), tint = Vinarium.colors.secondaryLabel) }
    }
}

@Composable
private fun Kinds(content: MoveContent, isMoving: Boolean, onAction: (MoveAction) -> Unit) = LazyColumn(contentPadding = PaddingValues(top = 4.dp, bottom = BOTTOM.dp)) {
    if (content.canStore && content.cellar != null) item("store") { OpenCellarCard(content.cellar.displayName, Modifier.padding(start = 20.dp, end = 20.dp, bottom = CARD_GAP.dp)) { onAction(MoveAction.Store) } }
    items(content.kinds, key = { it.title }) { kind ->
        MoveLooseShelf(kind.title, kind.wines, content.ringedBottleID, onTake = if (content.isFilling && !isMoving) { { onAction(MoveAction.Take(it)) } } else null)
    }
}

@Composable
private fun Rows(content: MoveContent, grid: MoveGrid, room: Float, list: LazyListState, isMoving: Boolean, onAction: (MoveAction) -> Unit) = BoxWithConstraints(Modifier.fillMaxSize().clipToBounds()) {
    val density = LocalDensity.current.density
    val layout = remember(room, grid.cols) { MoveLayout.of(room, grid.cols) }
    val before = if (content.cases.isEmpty()) 0 else 1
    val filter = Triple(grid.cellar.id, content.freeOnly, content.search)

    /** How far each row of a reserve is scrolled; a row filtered otherwise starts over. */
    val scrolls = remember(filter) { mutableMapOf<Int, LazyListState>() }
    fun scroll(row: MoveGrid.Row) = scrolls.getOrPut(row.row) {
        val step = (layout.width + MoveLayout.GAP) * density
        val offset = if (content.focus == null || content.isFiltered) 0f else layout.offset(content.focus.col, row.slots.size, room) * density
        LazyListState((offset / step).toInt(), (offset % step).toInt())
    }

    // A tall cellar opens on the bottle, or on the slot to fill, in the middle.
    val opening = remember(grid.cellar.id, content.isFiltered) { content.focus?.row?.takeIf { !content.isFiltered } }
    val viewport = maxHeight.value
    LaunchedEffect(grid.cellar.id, content.isFiltered) {
        if (isMoving) return@LaunchedEffect
        if (opening == null) list.scrollToItem(0) else list.scrollToItem(before + opening, -((viewport - layout.height) / 2 * density).toInt().coerceAtMost((MoveLayout.TOP * density + opening * layout.pitch * density).toInt()))
    }

    /** The last flight that is over; until then a slot shows free, its bottle in the air. */
    var landed by remember { mutableStateOf<MoveFlight?>(null) }
    val isStill = reduceMotion() || LocalInspectionMode.current
    val airborne = content.flight?.takeIf { it !== landed && !isStill }

    /** Where a slot is drawn, its row scrolled as it is; null out of the filter. */
    fun origin(slot: GridSlot): Offset? {
        val line = content.rows.indexOfFirst { it.row == slot.row }
        val index = content.rows.getOrNull(line)?.slots?.indexOf(slot)?.takeIf { it >= 0 } ?: return null
        val seen = list.layoutInfo.visibleItemsInfo.firstOrNull { it.index >= before } ?: return null
        val scrolled = if (!layout.isWide) 0f else scroll(content.rows[line]).let { it.firstVisibleItemIndex * (layout.width + MoveLayout.GAP) * density + it.firstVisibleItemScrollOffset }
        // Item offsets are counted from after the top padding.
        return Offset(layout.x(index) * density - scrolled, seen.offset + (line + before - seen.index) * layout.pitch * density + (MoveLayout.RING + MoveLayout.TOP) * density)
    }

    LazyColumn(Modifier.fillMaxSize(), list, PaddingValues(top = MoveLayout.TOP.dp, bottom = BOTTOM.dp), userScrollEnabled = !isMoving) {
        if (content.cases.isNotEmpty()) item("cases") { MoveLooseShelf(L("Caisses"), content.cases, content.ringedBottleID) { onAction(MoveAction.Take(it)) } }
        items(content.rows, key = { "${grid.cellar.id}-${it.row}" }) { row ->
            MoveRowShelf(row, layout, scroll(row), moveSheetGround) { slot ->
                val bottle = if (airborne?.legs?.any { it.to == slot } == true) null else grid.slots[slot]
                Cell(slot, bottle, layout, content, isDimmed = content.isFilling && bottle == null && slot != content.target && airborne == null, isMoving) { onAction(MoveAction.Tap(slot)) }
            }
        }
    }
    if (airborne != null) for (leg in airborne.legs) {
        val (from, to) = remember(airborne, leg) { origin(leg.from) to origin(leg.to) }
        if (from != null && to != null) key(airborne, leg) { MovingThumbnail(leg, layout.cellSize, from, to) { if (leg.isLeading) landed = airborne } }
        else if (leg.isLeading) LaunchedEffect(airborne) { landed = airborne }
    }
    content.taken?.let { taken ->
        val at = origin(taken.slot) ?: return@let
        Popup(remember(at) { AboveSlot(at, layout.width * density, layout.height * density, 8 * density) }, { onAction(MoveAction.DismissTaken) }, PopupProperties(focusable = true)) {
            TakenBubble(taken) { onAction(MoveAction.Exchange) }
        }
    }
}

@Composable
private fun Cell(slot: GridSlot, bottle: MoveBottle?, layout: MoveLayout, content: MoveContent, isDimmed: Boolean, isMoving: Boolean, onTap: () -> Unit) {
    val spoken = if (bottle == null) L("Emplacement libre %@", slot.label) else listOfNotNull(slot.label, bottle.look.title, bottle.look.subtitle).joinToString(", ")
    val isRinged = bottle != null && bottle.id == content.ringedBottleID
    val ring = if (isRinged) MoveRing.MOVED else if (content.isFilling && bottle == null && slot == content.target) MoveRing.TARGET else null
    val way = if (content.isFilling && bottle == null) Modifier.clearAndSetSemantics {} else Modifier.pressed(!isMoving, onTap).semantics {
        contentDescription = spoken
        selected = isRinged
    }
    // A bottle coming from elsewhere has no way to show: it settles in its slot.
    if (content.flight != null || LocalInspectionMode.current || reduceMotion()) MoveThumbnail(bottle?.look, slot.column, layout.cellSize, way.dimmed(isDimmed), ring = ring)
    else AnimatedContent(bottle, way.dimmed(isDimmed), { (fadeIn(Motion.snappy()) + scaleIn(Motion.snappy(), 0.6f)) togetherWith fadeOut() using null }, contentKey = { it?.id }, label = "slot") {
        MoveThumbnail(it?.look, slot.column, layout.cellSize, ring = if (it?.id == bottle?.id) ring else null)
    }
}

private fun Modifier.dimmed(isDimmed: Boolean) = graphicsLayer { alpha = if (isDimmed) 0.4f else 1f }

/** Centred over the slot, or under it at the top of the screen. */
private class AboveSlot(private val slot: Offset, private val width: Float, private val height: Float, private val gap: Float) : PopupPositionProvider {
    override fun calculatePosition(anchorBounds: IntRect, windowSize: IntSize, layoutDirection: LayoutDirection, popupContentSize: IntSize): IntOffset {
        val x = anchorBounds.left + slot.x + width / 2 - popupContentSize.width / 2
        val over = anchorBounds.top + slot.y - gap - popupContentSize.height
        return IntOffset(
            x.toInt().coerceIn(gap.toInt(), maxOf(gap.toInt(), windowSize.width - popupContentSize.width - gap.toInt())),
            (if (over > gap) over else anchorBounds.top + slot.y + height + gap).toInt(),
        )
    }
}

/** Who stands in the slot chosen, and the exchange that puts the bottle there all the same. */
@Composable
private fun TakenBubble(taken: MoveContent.Taken, onExchange: () -> Unit) = Row(
    Modifier.widthIn(max = 326.dp).shadow(14.dp, RoundedCornerShape(24.dp)).background(Vinarium.colors.background, RoundedCornerShape(24.dp)).padding(start = 18.dp, end = 12.dp, top = 12.dp, bottom = 12.dp),
    Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
) {
    Column(Modifier.weight(1f, fill = false), Arrangement.spacedBy(1.dp)) {
        Text(taken.title, style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
        taken.subtitle?.let { Text(it, style = Vinarium.type.footnote, color = Vinarium.colors.secondaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis) }
    }
    Box(Modifier.clip(CircleShape).background(Vinarium.colors.accent).clickable(role = Role.Button, onClick = onExchange).padding(horizontal = 14.dp, vertical = 8.dp)) {
        Text(L("Échanger"), style = Vinarium.type.body.copy(fontWeight = FontWeight.SemiBold), color = Color.White, maxLines = 1)
    }
}

@Preview
@Composable
private fun BottleMovePagePreview() = PreviewSurface { BottleMovePage(CellarFixtures.move("bas")) {} }
