package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.components.molecules.CellarCountTag
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeWineBackdrop
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.MemberTag
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork
import com.polyforms.vinarium.shared.components.organisms.labelText
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

sealed interface ActivityRowStyle {
    /** The journal: every row as high, the arrow in its middle. */
    data object Regular : ActivityRowStyle

    /** The home: as low as its text, the arrow on the name's line, below the period the row opens. The bottle runs behind both. */
    data class Compact(val period: String?) : ActivityRowStyle
}

/** One movement: the same direction, timeline and bottle on the home and in the full journal. */
@Composable
fun CellarActivityRow(
    event: HistoryEvent, ground: Color, isFirst: Boolean, isLast: Boolean, modifier: Modifier = Modifier,
    style: ActivityRowStyle = ActivityRowStyle.Regular, exitCount: Int = 1, caption: @Composable () -> Unit,
) {
    val isLargeText = LocalDensity.current.fontScale > 1.5f
    val thread = Vinarium.colors.quaternaryLabel
    Box(modifier.fillMaxWidth().clipToBounds()) {
        if (!isLargeText) Portrait(event, ground, Modifier.matchParentSize())
        var arrow by remember { mutableIntStateOf(0) }
        Layout(
            {
                Marker(event.isEntry, ground)
                Box { (style as? ActivityRowStyle.Compact)?.period?.let { Text(it, Modifier.clearAndSetSemantics {}, style = Vinarium.type.footnote, color = Vinarium.colors.secondaryLabel, maxLines = 1) } }
                Name(event, exitCount)
                Box { caption() }
            },
            Modifier.drawBehind {
                // From one arrow to the next: the first and the last start or end at their own.
                if (!(isFirst && isLast)) drawRect(thread, Offset(24.dp.toPx(), if (isFirst) arrow.toFloat() else 0f), Size(1.5.dp.toPx(), (if (isLast) arrow.toFloat() else size.height) - if (isFirst) arrow else 0))
            },
        ) { (icon, opening, name, words), constraints ->
            val start = 48.dp.roundToPx()
            val room = Constraints(maxWidth = maxOf(0, constraints.maxWidth - start - (if (isLargeText) 14 else 94).dp.roundToPx()))
            val mark = icon.measure(Constraints())
            val (period, title, text) = Triple(opening.measure(room), name.measure(room), words.measure(room))
            val isRegular = style == ActivityRowStyle.Regular
            val gap = (if (isRegular) 4 else 3).dp.roundToPx()
            val (above, below) = if (isRegular) 12.dp.roundToPx() to 12.dp.roundToPx() else 9.dp.roundToPx() to 10.dp.roundToPx()
            val head = if (period.height == 0) 0 else period.height + gap
            val whole = head + title.height + (if (text.height == 0) 0 else gap + text.height)
            val height = maxOf(whole + above + below, if (isRegular) 79.dp.roundToPx() else 0)
            val top = if (isRegular) (height - whole) / 2 else above
            arrow = if (isRegular) height / 2 else top + head + title.height / 2
            layout(constraints.maxWidth, height) {
                mark.place(24.dp.roundToPx() + 0.75.dp.roundToPx() - mark.width / 2, arrow - mark.height / 2)
                period.place(start, top)
                title.place(start, top + head)
                text.place(start, top + head + title.height + gap)
            }
        }
    }
}

@Composable
private fun Marker(isEntry: Boolean, ground: Color) {
    val isDark = Vinarium.colors.isDark
    val spoken = if (isEntry) L("Entrée") else L("Sortie")
    val fill = if (isEntry) { if (isDark) Color(0xFF37B87B) else Color(0xFF218454) } else if (isDark) Color(0xFFEE6470) else Color(0xFFC83C48)
    Box(Modifier.background(ground).padding(vertical = 4.dp).size(18.dp).background(fill, CircleShape).semantics { contentDescription = spoken }, Alignment.Center) {
        Icon(Symbol(if (isEntry) "arrow.down" else "arrow.up"), null, Modifier.size(12.dp), tint = ground)
    }
}

@Composable
private fun Name(event: HistoryEvent, exitCount: Int) = Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
    Text(
        listOfNotNull(event.name, event.vintage?.toString()).joinToString(" "), Modifier.weight(1f, fill = false),
        style = Vinarium.type.callout.copy(fontWeight = FontWeight.SemiBold, letterSpacing = (-0.4).sp), color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis,
    )
    if (!event.isEntry && exitCount > 1) CellarCountTag(exitCount, spoken = L("%lld bouteilles sorties", exitCount))
}

/** The bottle, turned around its label at the row's end, over its wine's ground. */
@Composable
private fun Portrait(event: HistoryEvent, ground: Color, modifier: Modifier) = Box(modifier.clearAndSetSemantics {}, Alignment.CenterEnd) {
    val style = remember(event) { event.style }
    val label = style.labelCenter
    // At the same height a flask can be twice as wide as a wine bottle and run under the text: it is scaled down.
    val fit = if (event.beverageType == BeverageType.WINE) 1f else minOf(1f, 100 / style.outline.width())
    val height = 198 * fit
    val scale = height / 300
    Box(Modifier.width(130.dp).fillMaxHeight().clipToBounds()) {
        HomeWineBackdrop(event.tint, square = true)
        Box(Modifier.fillMaxSize().background(Brush.horizontalGradient(listOf(ground, ground.copy(alpha = 0f)))))
        BottleArtwork(
            style, remember(event) { event.labelText }, height.dp,
            Modifier.align(Alignment.CenterStart).wrapContentSize(Alignment.CenterStart, unbounded = true)
                .offset((130 - (if (fit < 1) 42 else 48) - label.x * scale).dp, (height / 2 - label.y * scale).dp)
                .graphicsLayer {
                    transformOrigin = TransformOrigin(label.x / style.canvasWidth, label.y / 300f)
                    rotationZ = 28f
                },
            legible = true,
        )
    }
}

@Preview
@Composable
private fun CellarActivityRowPreview() = PreviewSurface {
    val events = CellarFixtures.history().events.map { it.wine }
    Column {
        CellarActivityRow(events[0], Vinarium.colors.background, isFirst = true, isLast = false) { MemberTag("Camille") }
        CellarActivityRow(events[1], Vinarium.colors.background, isFirst = false, isLast = true, style = ActivityRowStyle.Compact("Cette semaine"), exitCount = 2) { SlotTag(events[1].place, size = SlotTagSize.COMPACT) }
    }
}
