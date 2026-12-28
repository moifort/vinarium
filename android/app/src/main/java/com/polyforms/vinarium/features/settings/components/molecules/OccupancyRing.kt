package com.polyforms.vinarium.features.settings.components.molecules

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Vinarium
import java.text.NumberFormat

private val ringStart = Color(0xFF800529)
private val ringEnd = Color(0xFFF2386E)

/** How full a cellar is: a dimmed track, and a wine-coloured arc that closes as bottles are placed. */
@Composable
fun OccupancyRing(placed: Int, capacity: Int, modifier: Modifier = Modifier) {
    val fraction = if (capacity > 0) (placed.toFloat() / capacity).coerceIn(0f, 1f) else 0f
    val isStill = LocalInspectionMode.current
    val shown = remember { Animatable(if (isStill) fraction else 0f) }
    LaunchedEffect(fraction) { shown.animateTo(fraction, spring(dampingRatio = 0.8f, stiffness = 60f)) }
    val title = L("Bouteilles placées")
    Row(
        modifier.padding(16.dp).clearAndSetSemantics { contentDescription = "$title, $placed / $capacity" },
        horizontalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Box(Modifier.size(96.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.fillMaxSize()) {
                val width = 16.dp.toPx()
                val sweep = shown.value.coerceIn(0f, 1f)
                drawCircle(ringEnd.copy(alpha = 0.2f), radius = (size.minDimension - width) / 2, style = Stroke(width))
                if (sweep > 0f) {
                    // The empty part is split between both ends, so each round cap keeps its own colour.
                    val gap = (1f + sweep) / 2
                    val brush = Brush.sweepGradient(0f to ringStart, sweep to ringEnd, gap to ringEnd, gap to ringStart, 1f to ringStart)
                    rotate(-90f) {
                        drawArc(
                            brush,
                            startAngle = 0f,
                            sweepAngle = 360f * sweep,
                            useCenter = false,
                            topLeft = Offset(width / 2, width / 2),
                            size = Size(size.width - width, size.height - width),
                            style = Stroke(width, cap = StrokeCap.Round),
                        )
                    }
                }
            }
            Text(NumberFormat.getPercentInstance().format(fraction), style = Vinarium.type.headline.copy(fontWeight = FontWeight.Bold), color = Vinarium.colors.label)
        }
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel)
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Text("$placed", Modifier.alignByBaseline(), style = Vinarium.type.largeTitle, color = ringEnd)
                Text("/ $capacity", Modifier.alignByBaseline(), style = Vinarium.type.title3, color = Vinarium.colors.secondaryLabel)
            }
        }
    }
}

@Preview
@Composable
private fun OccupancyRingPreview() = PreviewSurface {
    FormSection {
        OccupancyRing(0, 48)
        OccupancyRing(31, 48)
        OccupancyRing(48, 48)
    }
}
