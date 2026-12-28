package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveCard
import com.polyforms.vinarium.features.cellar.CaveRails
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarStock
import com.polyforms.vinarium.features.cellar.CuveeSlot
import com.polyforms.vinarium.features.cellar.LETTERED_ROWS
import com.polyforms.vinarium.features.cellar.rowLetter
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.PriceTag
import com.polyforms.vinarium.shared.components.atoms.PriceTagContent
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import kotlin.math.roundToInt

private const val WINDOW_ROWS = 6
private const val WINDOW_COLS = 10

/**
 * A wine's card unfolded across the cave in a large reserve: the whole reserve in small, the wine's
 * bottles lit and the run being read framed; the runs to choose from; and the run's neighbourhood slot
 * by slot, each bottle opening its page. The label folds the card back (`CaveReserveMap.swift`).
 */
@Composable
fun CaveReserveMap(card: CaveCard, reserve: CaveRails.Reserve, width: Dp, modifier: Modifier = Modifier, onFold: () -> Unit, onOpen: (bottleID: String) -> Unit) {
    var selected by remember(reserve) { mutableIntStateOf(0) }
    val runs = remember(reserve) { reserve.runs }
    val run = runs.getOrNull(selected.coerceAtMost(runs.size - 1)).orEmpty()
    // The label on the left, the name beside it rather than over it.
    val height = (width.value / 3.1f).roundToInt().dp
    Column(modifier.width(width).clip(RoundedCornerShape(16.dp)).background(Vinarium.colors.secondaryBackground)) {
        Box(Modifier.size(width, height).clickable(onClickLabel = L("Replier"), onClick = onFold).semantics(mergeDescendants = true) { contentDescription = card.spoken }) {
            CaveCardArt(card, DpSize(width, height))
            CaveCardCaption(card, Modifier.align(Alignment.CenterStart).padding(start = 128.dp, end = 78.dp), isLarge = true)
            card.price?.let { PriceTag(PriceTagContent.Price(it), Modifier.align(Alignment.TopEnd).padding(11.dp), compact = true) }
        }
        Column(Modifier.fillMaxWidth().padding(14.dp), Arrangement.spacedBy(14.dp)) {
            Overview(reserve, run)
            Runs(runs, selected.coerceAtMost(runs.size - 1)) { selected = it }
            if (run.isNotEmpty()) Neighbourhood(reserve, run, onOpen)
        }
    }
}

private fun rowLabel(reserve: CaveRails.Reserve, row: Int) = reserve.bottles.firstOrNull { it.row == row }?.rowLabel ?: rowLetter(minOf(row, LETTERED_ROWS - 1))

/** The whole reserve, its columns numbered above and its rows named beside. */
@Composable
private fun Overview(reserve: CaveRails.Reserve, run: List<CuveeSlot>) {
    val (lit, rest) = Vinarium.colors.planLit to Vinarium.colors.planSlot
    val mark = TextStyle(fontSize = 10.sp, lineHeight = 12.sp, color = Vinarium.colors.secondaryLabel)
    val measurer = rememberTextMeasurer()
    val filled = remember(reserve) { reserve.bottles.map { it.row to it.col }.toSet() }
    val spoken = reserve.runs.joinToString(", ", "${reserve.name}, ") { CellarStock.runLabel(it) }
    val step = if (reserve.cols > 50) 20 else if (reserve.cols > 20) 10 else 5
    val columns = listOf(1) + (step..reserve.cols step step)
    val rows = if (reserve.rows > 2) listOf(0, (reserve.rows - 1) / 2, reserve.rows - 1) else (0 until reserve.rows).toList()
    BoxWithConstraints(Modifier.fillMaxWidth().clearAndSetSemantics { contentDescription = spoken }) {
        val cell = (maxWidth - 18.dp) / maxOf(reserve.cols, 1)
        Canvas(Modifier.fillMaxWidth().height(16.dp + cell * reserve.rows)) {
            val pitch = cell.toPx()
            val origin = Offset(18.dp.toPx(), 16.dp.toPx())
            for (column in columns) {
                val text = measurer.measure("$column", mark)
                drawText(text, topLeft = Offset((origin.x + (column - 0.5f) * pitch - text.size.width / 2).coerceAtMost(size.width - text.size.width), 0f))
            }
            for (row in rows) {
                val text = measurer.measure(rowLabel(reserve, row), mark.copy(fontWeight = FontWeight.Medium))
                val y = origin.y + (row + 0.5f) * pitch - text.size.height / 2
                drawText(text, topLeft = Offset(9.dp.toPx() - text.size.width / 2, y.coerceIn(origin.y, maxOf(origin.y, size.height - text.size.height))))
            }
            val dot = maxOf(1.2.dp.toPx(), pitch * 0.62f)
            for (row in 0 until reserve.rows) for (col in 0 until reserve.cols) {
                val isLit = (row to col) in filled
                val side = if (isLit) dot * 1.8f else dot
                val center = origin + Offset((col + 0.5f) * pitch, (row + 0.5f) * pitch)
                drawRect(if (isLit) lit else rest, center - Offset(side / 2, side / 2), Size(side, side))
            }
            val (first, last) = (run.firstOrNull() ?: return@Canvas) to run.last()
            val (outX, outY) = maxOf(6.dp.toPx(), pitch * 2) to maxOf(5.dp.toPx(), pitch * 1.6f)
            val place = origin + Offset(first.col * pitch - outX, first.row * pitch - outY)
            val around = Size((last.col - first.col + 1) * pitch + 2 * outX, pitch + 2 * outY)
            drawRoundRect(lit.copy(alpha = lit.alpha * 0.12f), place, around, CornerRadius(5.dp.toPx()))
            drawRoundRect(lit, place, around, CornerRadius(5.dp.toPx()), Stroke(1.2.dp.toPx()))
        }
    }
}

@Composable
private fun Runs(runs: List<List<CuveeSlot>>, selected: Int, onSelect: (Int) -> Unit) {
    Row(Modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(8.dp)) {
        runs.forEachIndexed { index, run ->
            val isSelected = index == selected
            Box(
                Modifier.heightIn(min = 36.dp).clip(CircleShape).background(if (isSelected) Vinarium.colors.wine else Vinarium.colors.background).selectable(isSelected, role = Role.Tab) { onSelect(index) }.padding(horizontal = 18.dp),
                contentAlignment = Alignment.Center,
            ) { Text(CellarStock.runLabel(run), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = if (isSelected) Color.White else Vinarium.colors.label) }
        }
    }
}

/** The first row or column shown, so [center] sits in the window. */
private fun window(center: Int, count: Int, total: Int) = if (total <= count) 0 else (center - count / 2).coerceIn(0, total - count)

@Composable
private fun Neighbourhood(reserve: CaveRails.Reserve, run: List<CuveeSlot>, onOpen: (String) -> Unit) {
    val (rows, cols) = minOf(WINDOW_ROWS, reserve.rows) to minOf(WINDOW_COLS, reserve.cols)
    val first = run[0]
    val firstRow = window(first.row, rows, reserve.rows)
    val firstCol = window(first.col + (run.size - 1) / 2, cols, reserve.cols)
    val runCols = run.map { it.col }.toSet()
    val bottles = remember(reserve) { reserve.bottles.associateBy { it.row to it.col } }
    val (lit, rest) = Vinarium.colors.planLit to Vinarium.colors.planSlot
    @Composable
    fun mark(text: String, isOn: Boolean, plain: FontWeight, modifier: Modifier) = Box(modifier, contentAlignment = Alignment.Center) {
        Text(text, fontSize = 11.sp, lineHeight = 13.sp, fontWeight = if (isOn) FontWeight.Bold else plain, color = if (isOn) lit else Vinarium.colors.secondaryLabel, maxLines = 1, softWrap = false, overflow = TextOverflow.Visible)
    }
    Column(
        Modifier.fillMaxWidth().background(Vinarium.colors.background, RoundedCornerShape(14.dp)).padding(vertical = 12.dp),
        Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally,
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Spacer(Modifier.width(14.dp))
            for (col in firstCol until firstCol + cols) mark("${col + 1}", col in runCols, FontWeight.Normal, Modifier.width(24.dp))
        }
        for (row in firstRow until firstRow + rows) Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
            mark(rowLabel(reserve, row), row == first.row, FontWeight.Medium, Modifier.width(14.dp))
            for (col in firstCol until firstCol + cols) {
                val bottle = bottles[row to col]
                if (bottle == null) Box(Modifier.size(24.dp).padding(3.dp).background(rest, CircleShape)) else {
                    val spoken = L("Position %@", bottle.label)
                    Box(
                        Modifier.size(24.dp).then(if (row == first.row && col in runCols) Modifier.border(1.2.dp, lit, CircleShape) else Modifier)
                            .plainClickable { onOpen(bottle.beverageID) }.semantics { contentDescription = spoken }.padding(3.dp).background(lit, CircleShape),
                    )
                }
            }
        }
    }
}

@Preview
@Composable
private fun CaveReserveMapPreview() = PreviewSurface {
    val card = CaveCard.of(CellarFixtures.wines[0])
    CaveReserveMap(card, CaveRails.Reserve("Grande réserve", 26, 100, card.slots.filter { it.cellarID == "reserve" }), 353.dp, Modifier.padding(16.dp), {}) {}
}
