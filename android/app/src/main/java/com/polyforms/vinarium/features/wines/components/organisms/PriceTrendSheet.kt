package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.PriceCurve
import com.polyforms.vinarium.features.wines.PriceTrend
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.compact
import com.polyforms.vinarium.shared.compactDay
import com.polyforms.vinarium.shared.components.atoms.ConfirmButton
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.platform.SheetBar
import java.time.Instant
import kotlin.math.abs
import kotlin.math.max

/** The price in full: a finger on the curve reads any month, and the owner corrects what the bottle cost at entry. */
@Composable
fun PriceTrendSheet(trend: PriceTrend, canEdit: Boolean, onClose: () -> Unit, /** Saves the corrected entry price, in euros. */ onSave: suspend (Double) -> Unit) {
    val recorded = Money.editableText(trend.entry.price)
    var typed by remember(trend) { mutableStateOf(recorded) }
    var read by remember { mutableStateOf<Int?>(null) }
    val focus = LocalFocusManager.current
    val corrected = if (typed == recorded) null else Money.number(typed)?.takeIf { it > 0 }?.let(Money::toEur)
    Column(Modifier.fillMaxWidth().imePadding().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(bottom = 16.dp)) {
        SheetBar(L("Prix"), leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose) }) {
            if (corrected != null) ConfirmButton(L("Enregistrer")) {
                focus.clearFocus()
                onSave(corrected)
            }
        }
        Figures(trend, read, Modifier.padding(horizontal = 20.dp))
        Chart(trend, read, Modifier.padding(top = 8.dp)) { read = it }
        Column(Modifier.padding(horizontal = 20.dp).padding(top = 14.dp)) {
            Line(L("À l'entrée"), trend.entry.date) {
                if (canEdit) {
                    val label = L("Prix à l'entrée")
                    PlainTextField(
                        typed, { typed = it }, "0", Modifier.widthIn(max = 180.dp).width(IntrinsicSize.Min).semantics { contentDescription = label },
                        style = figure, keyboardType = KeyboardType.Decimal, textAlign = TextAlign.End,
                    ) { field ->
                        Row(Modifier.height(44.dp).background(Vinarium.colors.tertiaryFill, RoundedCornerShape(12.dp)).padding(horizontal = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                            Box(Modifier.widthIn(min = 44.dp).weight(1f)) { field() }
                            Text(Money.symbol, style = figure, color = Vinarium.colors.label)
                        }
                    }
                } else Text(Money.glued(trend.entry.price), style = figure, color = Vinarium.colors.label)
            }
            Line(L("Aujourd'hui"), trend.current.date) { Text(Money.glued(trend.current.price), style = figure, color = Vinarium.colors.label) }
        }
    }
}

private val figure @Composable get() = Vinarium.type.headline.copy(fontFeatureSettings = "tnum")
private fun month(date: Instant) = date.day.compact("MMMy")

@Composable
private fun Figures(trend: PriceTrend, read: Int?, modifier: Modifier) {
    val shown = read?.let(trend.points::get) ?: trend.current
    val difference = shown.price - trend.entry.price
    val change = shown.price / trend.entry.price - 1
    val direction = PriceTrend.directionOf(change)
    val percent = PriceTrend.label(change)
    Column(modifier.semantics(mergeDescendants = true) {}, Arrangement.spacedBy(2.dp)) {
        Text(if (read == null) L("Prix actuel") else month(shown.date), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel)
        Text(Money.glued(shown.price), style = TextStyle(fontSize = 38.sp, lineHeight = 45.sp, fontWeight = FontWeight.Bold, letterSpacing = (-1.4).sp, fontFeatureSettings = "tnum"), color = Vinarium.colors.label)
        Text(
            if (direction == PriceTrend.Direction.FLAT) percent else "${if (difference > 0) "+" else "−"}${Money.glued(abs(difference))} · $percent",
            style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum"), color = direction.tint,
        )
    }
}

@Composable
private fun Chart(trend: PriceTrend, read: Int?, modifier: Modifier, onRead: (Int?) -> Unit) {
    val colors = Vinarium.colors
    val tint = trend.direction.tint
    val ground = colors.groupedBackground
    val haptics = LocalHapticFeedback.current
    fun curve(width: Float, density: Float) = PriceCurve.points(trend, 20 * density, max(21 * density, width - 20 * density), 10 * density, 132 * density)
    Column(modifier.clearAndSetSemantics {}, Arrangement.spacedBy(6.dp)) {
        Canvas(
            Modifier.fillMaxWidth().height(150.dp).pointerInput(trend) {
                // Sideways only: a drag down still closes the sheet.
                var last: Int? = null
                fun follow(x: Float) {
                    val points = curve(size.width.toFloat(), density)
                    val nearest = points.indices.minBy { abs(points[it].x - x) }
                    if (nearest != last) {
                        last = nearest
                        onRead(nearest)
                        haptics.performHapticFeedback(HapticFeedbackType.SegmentFrequentTick)
                    }
                }
                fun release() {
                    last = null
                    onRead(null)
                }
                detectHorizontalDragGestures(onDragStart = { follow(it.x) }, onDragEnd = ::release, onDragCancel = ::release) { change, _ ->
                    change.consume()
                    follow(change.position.x)
                }
            },
        ) {
            val points = curve(size.width, density)
            val (first, last) = points.first() to points.last()
            val line = PriceCurve.line(points)
            val area = Path().apply {
                addPath(line)
                lineTo(last.x, size.height)
                lineTo(first.x, size.height)
                close()
            }
            drawPath(area, Brush.verticalGradient(listOf(tint.copy(alpha = 0.3f), tint.copy(alpha = 0f))))
            // The entry price, to read every month against.
            drawLine(colors.secondaryLabel.copy(alpha = 0.45f), first, Offset(last.x, first.y), 1.4f * density, pathEffect = PathEffect.dashPathEffect(floatArrayOf(3 * density, 4 * density)))
            drawPath(line, tint, style = Stroke(2.6f * density, cap = StrokeCap.Round, join = StrokeJoin.Round))
            val point = read?.let(points::get) ?: last
            if (read != null) drawLine(colors.secondaryLabel.copy(alpha = 0.3f), Offset(point.x, 0f), Offset(point.x, size.height), density)
            drawCircle(ground, 5.6f * density, point)
            drawCircle(tint, 3.6f * density, point)
        }
        Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp), Arrangement.SpaceBetween) {
            for (point in listOf(trend.entry, trend.current)) Text(month(point.date), style = Vinarium.type.footnote, color = colors.secondaryLabel)
        }
    }
}

@Composable
private fun Line(title: String, date: Instant, value: @Composable () -> Unit) {
    VinariumDivider()
    Row(Modifier.fillMaxWidth().heightIn(min = 58.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(title, style = Vinarium.type.headline, color = Vinarium.colors.label)
            Text(date.day.compactDay, style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel)
        }
        value()
    }
}

@Preview
@Composable
private fun PriceTrendSheetPreview() = PreviewSurface { PriceTrendSheet(PriceTrend.sample(24.0, 34.0), true, {}) {} }
