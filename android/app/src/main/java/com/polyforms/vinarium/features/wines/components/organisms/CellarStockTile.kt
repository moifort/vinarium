package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarStock
import com.polyforms.vinarium.features.cellar.components.organisms.CellarPlan
import com.polyforms.vinarium.features.cellar.components.organisms.CellarPlanSize
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.glass
import kotlin.math.abs

/**
 * Where the wine stands in the cellar: the whole cellar with its bottles lit, their coordinates beside
 * it, the cellar's name under them. With bottles in several cellars, a tap opens the list of them and
 * a swipe goes from one to the next; the move sheet is then behind a long press. Otherwise a tap opens
 * the move sheet.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun CellarStockTile(stocks: List<CellarStock>, modifier: Modifier = Modifier, /** TalkBack also announces the time in the cellar. */ status: String? = null, onMove: () -> Unit) {
    if (stocks.isEmpty()) return
    var selected by remember { mutableIntStateOf(0) }
    var isPicking by remember { mutableStateOf(false) }
    val shown = selected.coerceIn(stocks.indices)
    val stock = stocks[shown]
    val hasMany = stocks.size > 1
    val spoken = listOfNotNull(spoken(stock), status).joinToString(", ")
    Box(modifier) {
        Column(
            Modifier.fillMaxSize().defaultMinSize(minHeight = 112.dp).clip(RoundedCornerShape(19.dp)).background(Vinarium.colors.secondaryBackground)
                .then(if (isPicking) Modifier.border(1.5.dp, Vinarium.colors.wine.copy(alpha = 0.8f), RoundedCornerShape(19.dp)) else Modifier)
                .pointerInput(stocks.size) {
                    var travel = 0f
                    detectHorizontalDragGestures(onDragStart = { travel = 0f }, onDragEnd = {
                        if (hasMany && abs(travel) > 24.dp.toPx()) selected = (selected.coerceIn(stocks.indices) + if (travel < 0) 1 else stocks.size - 1) % stocks.size
                    }) { _, by -> travel += by }
                }
                .combinedClickable(null, null, onLongClick = onMove, onLongClickLabel = L("Déplacer"), onClickLabel = if (hasMany) L("Choisir la cave") else L("Déplacer")) {
                    if (hasMany) isPicking = true else onMove()
                }
                .clearAndSetSemantics { contentDescription = spoken }
                .padding(horizontal = 13.dp, vertical = 12.dp),
        ) {
            Row(Modifier.height(60.dp), verticalAlignment = Alignment.Top) {
                key(stock.id) { CellarPlan(stock.plan, pulses = true) }
                Spacer(Modifier.weight(1f).widthIn(min = 4.dp))
                Positions(stock.positions)
            }
            Spacer(Modifier.weight(1f).heightIn(min = 5.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Name(stock, Modifier.weight(1f))
                if (hasMany) {
                    Text("${shown + 1}/${stocks.size}", style = Vinarium.type.caption, color = Vinarium.colors.secondaryLabel)
                    Box(Modifier.size(21.dp).glass(), contentAlignment = Alignment.Center) { Icon(Symbol("chevron.down"), null, Modifier.size(15.dp), tint = Vinarium.colors.label) }
                }
            }
        }
        DropdownMenu(isPicking, { isPicking = false }, Modifier.width(310.dp), shape = RoundedCornerShape(24.dp), containerColor = Vinarium.colors.secondaryGroupedBackground) {
            stocks.forEachIndexed { index, choice ->
                if (index > 0) VinariumDivider(Modifier.padding(start = 88.dp))
                PickerRow(choice, index == shown) {
                    selected = index
                    isPicking = false
                }
            }
        }
    }
}

private fun spoken(stock: CellarStock) = (listOf(stock.name, L("%lld bouteilles", stock.count)) + stock.positions).joinToString(", ")

@Composable
private fun Name(stock: CellarStock, modifier: Modifier = Modifier) =
    Text(stock.name, modifier, style = Vinarium.type.headline.copy(letterSpacing = (-0.5).sp), color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)

/** The coordinates one under the other: two stand whole, more scroll and melt away at the end that has more. */
@Composable
private fun Positions(positions: List<String>) {
    val scroll = rememberScrollState()
    Column(
        Modifier.fillMaxHeight()
            .then(
                if (positions.size <= 2) Modifier
                else Modifier.graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
                    drawContent()
                    val fade = 18.dp.toPx() / size.height
                    drawRect(
                        Brush.verticalGradient(
                            0f to if (scroll.value > 1) Color.Transparent else Color.Black, fade to Color.Black,
                            1 - fade to Color.Black, 1f to if (scroll.value < scroll.maxValue - 1) Color.Transparent else Color.Black,
                        ),
                        blendMode = BlendMode.DstIn,
                    )
                }.verticalScroll(scroll),
            ),
        Arrangement.spacedBy(6.dp), Alignment.End,
    ) { for (position in positions) SlotTag(BottlePlace.Slot(position), size = SlotTagSize.DENSE, ink = Vinarium.colors.planLit) }
}

/** One cellar of the list: its plan, then its coordinates above its name, as many as fit. */
@Composable
private fun PickerRow(stock: CellarStock, isShown: Boolean, onClick: () -> Unit) {
    val said = spoken(stock)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 69.dp).selectable(isShown, role = Role.RadioButton, onClick = onClick).semantics(mergeDescendants = true) { contentDescription = said }
            .padding(horizontal = 14.dp, vertical = 11.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Box(Modifier.width(62.dp)) { CellarPlan(stock.plan, size = CellarPlanSize.PICKER) }
        Column(Modifier.weight(1f), Arrangement.spacedBy(5.dp)) {
            if (stock.positions.isNotEmpty()) Row(horizontalArrangement = Arrangement.spacedBy(3.dp), verticalAlignment = Alignment.CenterVertically) {
                val most = if (stock.positions.any { it.length > 4 }) 2 else 3
                for (position in stock.positions.take(most)) SlotTag(BottlePlace.Slot(position), size = SlotTagSize.DENSE, ink = Vinarium.colors.planLit)
                if (stock.positions.size > most) Text("+${stock.positions.size - most}", style = Vinarium.type.caption2.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.planLit)
            }
            Name(stock)
        }
        Box(Modifier.size(18.dp)) { if (isShown) Icon(Symbol("checkmark"), null, tint = Vinarium.colors.wine) }
    }
}

@Preview(showBackground = true)
@Composable
private fun CellarStockTilePreview() = PreviewSurface {
    Row(Modifier.padding(16.dp).height(112.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        CellarStockTile(WineDetailFixtures.complete.slot!!.stocks, Modifier.weight(1f)) {}
        CellarStockTile(WineDetailFixtures.cellars.slot!!.stocks, Modifier.weight(1f)) {}
    }
}
