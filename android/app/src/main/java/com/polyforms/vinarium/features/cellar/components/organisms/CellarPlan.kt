package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarStock
import com.polyforms.vinarium.graphql.type.Plan
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import com.polyforms.vinarium.shared.platform.on
import kotlinx.coroutines.delay

enum class CellarPlanSize(internal val box: DpSize, internal val step: Dp, internal val pile: Dp, internal val zones: Zones) {
    /** Beside its slots on the wine's card. */
    TILE(DpSize(104.dp, 60.dp), 13.dp, 18.dp, Zones(86.dp, 9.6.dp, 2.dp, 3.dp, 2.dp)),

    /** In that card's list of cellars. */
    PICKER(DpSize(62.dp, 46.dp), 10.dp, 15.dp, Zones(60.dp, 7.2.dp, 1.5.dp, 2.5.dp, 1.dp)),

    /** Beside a cellar's name in the cave's search. */
    LIST(DpSize(60.dp, 38.dp), 7.5.dp, 9.dp, Zones(59.dp, 4.dp, 1.dp, 2.5.dp, 1.dp)),

    /** A reserve across the whole card of the cave's search. */
    WIDE(DpSize(104.dp, 60.dp), 13.dp, 18.dp, Zones(null, 6.dp, 3.dp, 2.5.dp, 2.dp));

    /** The plan's width, null across the whole card, then each zone's height, its distance to the next across and down, its corners. */
    internal class Zones(val width: Dp?, val height: Dp, val across: Dp, val down: Dp, val corner: Dp)
}

/**
 * A cellar drawn small, its bottles lit: dots for a small cellar, zones for a large reserve, a pin when
 * its size is unknown, stacked bottles for a cellar without slots. The whole cellar is always drawn:
 * its dots shrink to stay inside. Where it pulses, the lit bottles send out three waves when it
 * appears, then rest (`CellarPlan.swift`).
 */
@Composable
fun CellarPlan(plan: CellarStock.Plan, modifier: Modifier = Modifier, size: CellarPlanSize = CellarPlanSize.TILE, pulses: Boolean = false) {
    when (plan) {
        is CellarStock.Plan.Dots -> Dots(plan, size, pulses, modifier)
        is CellarStock.Plan.Zones -> Zones(plan.lit, size.zones, pulses, modifier)
        CellarStock.Plan.Pin -> Icon(Symbol("place.fill"), null, modifier.size(if (size == CellarPlanSize.LIST) 17.dp else 23.dp), tint = Vinarium.colors.planLit)
        CellarStock.Plan.Open -> BottlePile(modifier, size.pile)
    }
}

@Composable
private fun Dots(plan: CellarStock.Plan.Dots, size: CellarPlanSize, pulses: Boolean, modifier: Modifier) {
    val isRinged = size == CellarPlanSize.TILE || size == CellarPlanSize.WIDE
    val share = if (isRinged) 10f / 14 else 0.68f
    // No gap follows the last dot: without it the plan fills its place to the edge.
    val last = if (size == CellarPlanSize.LIST) 0f else 1 - share
    val step = minOf(size.step, size.box.width / (plan.cols - last), size.box.height / (plan.rows - last))
    val dot = step * share
    val gap = step - dot
    val (lit, rest) = Vinarium.colors.planLit to Vinarium.colors.planSlot
    val wave = if (pulses) slotPulse(plan) else null
    Canvas(modifier.size(dot * plan.cols + gap * (plan.cols - 1), dot * plan.rows + gap * (plan.rows - 1)).clearAndSetSemantics {}) {
        val (pitch, across) = step.toPx() to dot.toPx()
        for (index in 0 until plan.rows * plan.cols) {
            val center = Offset(index % plan.cols * pitch + across / 2, index / plan.cols * pitch + across / 2)
            val isLit = index in plan.lit
            // Without a ring, a lit dot stands out by its size.
            drawCircle(if (isLit) lit else rest, across / 2 * (if (isLit && !isRinged) 1.24f else 1f), center)
            if (isLit && isRinged) drawCircle(lit, across / 2 + pitch * 1.5f / 14, center, style = Stroke(1.dp.toPx()))
            if (isLit && wave != null && wave.value < 1) drawCircle(lit.copy(alpha = lit.alpha * 0.55f * (1 - wave.value)), across / 2 + pitch * 8 / 14 * wave.value, center)
        }
    }
}

/** A large reserve, its long rows cut in zones. */
@Composable
private fun Zones(on: Set<Int>, sizes: CellarPlanSize.Zones, pulses: Boolean, modifier: Modifier) {
    val (lit, rest) = Vinarium.colors.planLit to Vinarium.colors.planSlot
    val rows = CellarStock.ZONE_ROWS
    val cols = CellarStock.ZONE_COLS
    val wave = if (pulses) slotPulse(on) else null
    val width = sizes.width
    Canvas(modifier.then(if (width == null) Modifier.fillMaxWidth() else Modifier.width(width)).height(sizes.height * rows + sizes.down * (rows - 1)).clearAndSetSemantics {}) {
        val cell = Size((size.width - (cols - 1) * sizes.across.toPx()) / cols, sizes.height.toPx())
        val corner = CornerRadius(sizes.corner.toPx())
        for (index in 0 until rows * cols) {
            val origin = Offset(index % cols * (cell.width + sizes.across.toPx()), index / cols * (cell.height + sizes.down.toPx()))
            drawRoundRect(if (index in on) lit else rest, origin, cell, corner)
            if (index in on && wave != null && wave.value < 1) {
                val reach = 3.dp.toPx() * wave.value
                drawRoundRect(lit.copy(alpha = lit.alpha * 0.55f * (1 - wave.value)), origin - Offset(reach, reach), Size(cell.width + 2 * reach, cell.height + 2 * reach), corner)
            }
        }
    }
}

/** Three waves once the page has finished sliding in, from 0 to 1 each, then nothing. */
@Composable
private fun slotPulse(key: Any): State<Float> {
    val progress = remember(key) { Animatable(1f) }
    val isStill = reduceMotion()
    LaunchedEffect(progress) {
        if (isStill) return@LaunchedEffect
        delay(450)
        repeat(3) {
            progress.snapTo(0f)
            progress.animateTo(1f, tween(1000, easing = LinearOutSlowInEasing))
            delay(400)
        }
    }
    return progress.asState()
}

/** Bottles lying on one another, one of them lit in each row: a cellar without slots. */
@Composable
fun BottlePile(modifier: Modifier = Modifier, /** From the centre of a bottle to the next one in its row. */ pitch: Dp = 18.dp, lit: Color = Vinarium.colors.planLit, rest: Color = Vinarium.colors.planSlot) {
    Canvas(modifier.size(pitch * 3 + pitch * 0.844f, pitch * 0.917f * 2 + pitch * 0.844f).clearAndSetSemantics {}) {
        val unit = pitch.toPx()
        listOf(listOf(true, false), listOf(false, true, false), listOf(false, true, false, false)).forEachIndexed { row, bottles ->
            val left = size.width / 2 - (bottles.size - 1) * unit / 2
            bottles.forEachIndexed { index, isLit -> drawCircle(if (isLit) lit else rest, unit * 0.422f, Offset(left + index * unit, unit * (0.422f + row * 0.917f))) }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun CellarPlanPreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
        CellarPlan(CellarStock.Plan.Dots(4, 6, setOf(0, 9)))
        CellarPlan(CellarStock.Plan.Zones(setOf(3, 27)))
        CellarPlan(CellarStock.Plan.Pin)
        CellarPlan(CellarStock.Plan.Open, size = CellarPlanSize.PICKER)
    }
}
