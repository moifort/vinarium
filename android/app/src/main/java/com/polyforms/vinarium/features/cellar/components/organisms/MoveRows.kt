package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.GridSlot
import com.polyforms.vinarium.features.cellar.MoveBottle
import com.polyforms.vinarium.features.cellar.MoveFlight
import com.polyforms.vinarium.features.cellar.MoveGrid
import com.polyforms.vinarium.features.cellar.MoveLayout
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Vinarium
import kotlin.math.PI
import kotlin.math.sin

/** One row of the cellar, its tab perched on the left edge (`MoveRows.swift`). */
@Composable
fun MoveRowShelf(row: MoveGrid.Row, layout: MoveLayout, /** How far the row of a reserve is scrolled. */ state: LazyListState, ground: Color, modifier: Modifier = Modifier, cell: @Composable (GridSlot) -> Unit) = Box(modifier.fillMaxWidth().height(layout.pitch.dp)) {
    val (margin, ring) = MoveLayout.MARGIN.dp to MoveLayout.RING.dp
    val gap = Arrangement.spacedBy(MoveLayout.GAP.dp)
    if (layout.isWide) LazyRow(Modifier.fillMaxWidth().height((layout.height + 2 * MoveLayout.RING).dp), state, PaddingValues(horizontal = margin, vertical = ring), horizontalArrangement = gap) {
        items(row.slots, key = { it.col }) { cell(it) }
    } else Row(Modifier.padding(horizontal = margin, vertical = ring), gap) {
        for (slot in row.slots) key(slot.col) { cell(slot) }
    }
    CaveRowTab(row.label, Modifier.offset(y = (-7).dp), ground)
}

/** Bottles standing without a slot, under their kind or as cases. */
@Composable
fun MoveLooseShelf(title: String, wines: List<MoveGrid.LooseWine>, ringedBottleID: String?, modifier: Modifier = Modifier, /** Null when they are only there to be seen. */ onTake: ((MoveBottle) -> Unit)?) = Column(modifier.fillMaxWidth().height(MoveLayout.shelf.shelfHeight.dp)) {
    Text(title, Modifier.height(MoveLayout.TITLE.dp).padding(horizontal = 20.dp).semantics { heading() }, style = Vinarium.type.headline, color = Vinarium.colors.label)
    LazyRow(contentPadding = PaddingValues(horizontal = 20.dp, vertical = MoveLayout.RING.dp), horizontalArrangement = Arrangement.spacedBy(MoveLayout.GAP.dp)) {
        items(wines, key = { it.bottle.look.id }) { wine ->
            val look = wine.bottle.look
            val spoken = listOfNotNull(look.title, look.subtitle, if (wine.count > 1) L("%lld bouteilles en cave", wine.count) else null).joinToString(", ")
            Box((if (onTake != null) Modifier.pressed { onTake(wine.bottle) } else Modifier).semantics { contentDescription = spoken }) {
                MoveThumbnail(look, null, MoveLayout.shelf.cellSize, count = wine.count, ring = if (wine.bottle.id == ringedBottleID) MoveRing.MOVED else null)
            }
        }
    }
}

internal val MoveLayout.cellSize: DpSize get() = DpSize(width.dp, height.dp)

/** A slot gives way under the finger. */
@Composable
internal fun Modifier.pressed(enabled: Boolean = true, onClick: () -> Unit): Modifier {
    val source = remember { MutableInteractionSource() }
    val isPressed by source.collectIsPressedAsState()
    val scale by animateFloatAsState(if (isPressed) 0.94f else 1f, Motion.spring(0.25), label = "pressed")
    return graphicsLayer {
        scaleX = scale
        scaleY = scale
    }.clickable(source, null, enabled, role = Role.Button, onClick = onClick)
}

/** A bottle on its way to its new slot, lifted above the others. `from` and `to` are in pixels. */
@Composable
fun MovingThumbnail(leg: MoveFlight.Leg, size: DpSize, from: Offset, to: Offset, onLanded: () -> Unit) {
    val progress = remember { Animatable(0f) }
    LaunchedEffect(Unit) {
        progress.animateTo(1f, tween(MoveFlight.DURATION, easing = CubicBezierEasing(0.4f, 0.1f, 0.2f, 1f)))
        onLanded()
    }
    MoveThumbnail(
        leg.bottle.look, null, size,
        Modifier.zIndex(if (leg.isLeading) 1f else 0f).graphicsLayer {
            val lift = sin(progress.value * PI).toFloat()
            val scale = 1 + lift * if (leg.isLeading) 0.14f else -0.08f
            scaleX = scale
            scaleY = scale
            translationX = from.x + (to.x - from.x) * progress.value
            translationY = from.y + (to.y - from.y) * progress.value - lift * (if (leg.isLeading) 14 else -10) * density
            shadowElevation = 11.dp.toPx()
            shape = RoundedCornerShape(MoveThumbnail.radius)
        },
    )
}

/** The slots at their final size while the cellar is read. */
@Composable
fun MoveSkeleton(rows: Int, cols: Int, layout: MoveLayout) {
    val alpha by rememberInfiniteTransition(label = "waiting").animateFloat(1f, 0.45f, infiniteRepeatable(tween(1200, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "waiting")
    val spoken = L("Chargement de la cave...")
    Column(Modifier.fillMaxWidth().clipToBounds().graphicsLayer { this.alpha = alpha }.clearAndSetSemantics { contentDescription = spoken }.padding(start = MoveLayout.MARGIN.dp, top = (MoveLayout.TOP + MoveLayout.RING).dp), Arrangement.spacedBy(19.dp)) {
        repeat(rows) {
            Row(Modifier.wrapContentWidth(Alignment.Start, unbounded = true), Arrangement.spacedBy(MoveLayout.GAP.dp)) {
                repeat(minOf(cols, 9)) { Box(Modifier.size(layout.cellSize).background(Vinarium.colors.secondaryFill, RoundedCornerShape(MoveThumbnail.radius))) }
            }
        }
    }
}

@Preview
@Composable
private fun MoveRowsPreview() = PreviewSurface {
    val grid = CellarFixtures.moveGrid("bas")
    val layout = MoveLayout.of(393f, grid.cols)
    Column(Modifier.padding(vertical = 16.dp)) {
        MoveRowShelf(grid.shownRows()[0], layout, rememberLazyListState(), Vinarium.colors.background) { MoveThumbnail(grid.slots[it]?.look, it.column, layout.cellSize) }
        MoveLooseShelf("Whisky", CellarFixtures.moveGrid("placard").looseKinds()[0].wines, null) {}
        MoveSkeleton(1, 6, layout)
    }
}
