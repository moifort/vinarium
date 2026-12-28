package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.PriceCurve
import com.polyforms.vinarium.features.wines.PriceTrend
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import kotlin.math.max
import kotlin.math.min

/** What the bottle is worth today over the curve that led there from its entry price, on half a row beside its cellar. */
@Composable
fun PriceTrendCard(trend: PriceTrend, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val colors = Vinarium.colors
    val (tint, quiet, ground) = Triple(trend.direction.tint, PriceTrend.Direction.FLAT.tint, colors.secondaryBackground)
    val measurer = rememberTextMeasurer()
    val ink = colors.label
    val entry = L("%@ à l'entrée", Money.short(trend.entry.price))
    val now = L("Prix actuel")
    val said = listOf(now, Money.short(trend.current.price), PriceTrend.label(trend.change), entry).joinToString(", ")
    Canvas(
        modifier.defaultMinSize(minHeight = 112.dp).clip(RoundedCornerShape(19.dp)).background(ground).plainClickable(onClick = onClick).semantics { contentDescription = said },
    ) {
        val unit = density
        val (top, bottom) = if (trend.direction == PriceTrend.Direction.FLAT) 68f to 76f else 63f to 83f
        val curve = PriceCurve.points(trend, 0f, max(1f, size.width - 35 * unit), top * unit, bottom * unit)
        val (first, last) = curve.first() to curve.last()
        val line = PriceCurve.line(curve).apply { lineTo(size.width, last.y) }
        val area = Path().apply {
            addPath(line)
            lineTo(size.width, size.height)
            lineTo(first.x, size.height)
            close()
        }
        drawPath(area, Brush.verticalGradient(0f to tint.copy(alpha = 0.5f), 0.5f to tint.copy(alpha = 0.2f), 1f to tint.copy(alpha = 0f), startY = curve.minOf { it.y }, endY = size.height))
        drawPath(line, tint, style = Stroke(2.4f * unit, cap = StrokeCap.Round, join = StrokeJoin.Round))
        translate(top = -0.7f * unit) { drawPath(line, Color.White.copy(alpha = 0.45f), style = Stroke(0.7f * unit)) }
        drawCircle(ground, 5.6f * unit, last)
        drawCircle(tint, 3.6f * unit, last)

        // Each line's baseline sits at a height of the card.
        fun words(text: String, points: Float, weight: FontWeight, color: Color, baseline: Float, x: (Float) -> Float) {
            val laid = measurer.measure(text, TextStyle(fontSize = points.sp, fontWeight = weight, letterSpacing = (-0.025f * points).sp, color = color, fontFeatureSettings = "tnum"), maxLines = 1)
            drawText(laid, topLeft = Offset(x(laid.size.width.toFloat()), baseline - laid.firstBaseline))
        }
        words(now, 13.5f, FontWeight.Medium, quiet, 25 * unit) { 14 * unit }
        words(Money.short(trend.current.price), 26f, FontWeight.Bold, ink, 52 * unit) { 14 * unit }
        // Centred over the point, clear of the curve just before it.
        val peak = curve.filter { it.x > last.x - 29 * unit }.minOf { it.y }
        words(PriceTrend.label(trend.change), 15f, FontWeight.SemiBold, tint, peak - 12 * unit) { width -> min(last.x - width / 2, size.width - width - 6 * unit) }
        words(entry, 12.5f, FontWeight.Normal, quiet, 102 * unit) { 14 * unit }
    }
}

@Preview(showBackground = true)
@Composable
private fun PriceTrendCardPreview() = PreviewSurface {
    Row(Modifier.padding(16.dp).height(112.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        PriceTrendCard(PriceTrend.sample(24.0, 34.0), Modifier.weight(1f)) {}
        PriceTrendCard(PriceTrend.sample(58.0, 49.0), Modifier.weight(1f)) {}
    }
}
