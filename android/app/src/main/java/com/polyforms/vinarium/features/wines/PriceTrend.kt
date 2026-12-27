package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Moment
import com.polyforms.vinarium.shared.components.styles.Vinarium
import java.time.Duration
import java.time.Instant
import java.time.ZoneOffset
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.serialization.Serializable

/**
 * A bottle's price since it was added: what it cost at entry, then one market reading a month, oldest
 * first. The server gives none while there is nothing to compare.
 */
@Serializable
data class PriceTrend(val points: List<Point>) {
    @Serializable
    data class Point(/** In euros. */ val price: Double, val date: Moment)

    enum class Direction { UP, DOWN, FLAT }

    val entry: Point get() = points.first()
    val current: Point get() = points.last()

    /** 0.42 for a bottle worth 42 % more than at entry. */
    val change: Double get() = current.price / entry.price - 1
    val direction: Direction get() = directionOf(change)

    companion object {
        fun of(points: List<Point>): PriceTrend? = if (points.size > 1 && points[0].price > 0) PriceTrend(points) else null

        /**
         * Under ten percent the price has not moved: the shops found from one month to the next make it
         * vary that much by themselves.
         */
        fun directionOf(change: Double): Direction = if (change > 0.10) Direction.UP else if (change < -0.10) Direction.DOWN else Direction.FLAT

        /** "+42%", "−16%", or "Stable". */
        fun label(change: Double): String =
            if (directionOf(change) == Direction.FLAT) L("Stable") else "${if (change > 0) "+" else "−"}${"%,d".format((abs(change) * 100).roundToInt())}%"

        /** Monthly readings drifting from one price to another, for the previews and the tests. */
        fun sample(from: Double, to: Double, months: Int = 15): PriceTrend {
            val drift = listOf(0.0, 0.05, 0.12, 0.08, 0.1, 0.2, 0.33, 0.28, 0.42, 0.4, 0.55, 0.5, 0.68, 0.74, 0.85, 1.0)
            val end = Instant.ofEpochSecond(1_796_083_200).atZone(ZoneOffset.UTC)
            return PriceTrend(
                (0..months).map { index ->
                    val share = if (index == months) 1.0 else drift[index * (drift.size - 1) / months]
                    Point(from + (to - from) * share, end.minusMonths((months - index).toLong()).toInstant())
                },
            )
        }
    }
}

/**
 * The line of a price history: where each reading falls in a frame, and the smooth path through them.
 * It never rises above a peak nor dips under a trough the readings do not have.
 */
object PriceCurve {
    /**
     * Readings placed by their date across `x`, by their price down `y` (its top first). A small move
     * stays small: the scale covers a quarter of the entry price at least.
     */
    fun points(trend: PriceTrend, left: Float, right: Float, top: Float, bottom: Float): List<Offset> {
        val prices = trend.points.map { it.price }
        val (least, most) = prices.min() to prices.max()
        val padding = max(0.0, trend.entry.price * 0.25 - (most - least)) / 2
        val (low, high) = least - padding to most + padding
        val span = Duration.between(trend.entry.date, trend.current.date).toMillis()
        return trend.points.mapIndexed { index, point ->
            val progress = if (span > 0) Duration.between(trend.entry.date, point.date).toMillis().toDouble() / span else index.toDouble() / (trend.points.size - 1)
            Offset(left + (right - left) * progress.toFloat(), top + (bottom - top) * ((high - point.price) / (high - low)).toFloat())
        }
    }

    fun line(points: List<Offset>): Path = Path().apply {
        val first = points.firstOrNull() ?: return@apply
        moveTo(first.x, first.y)
        val slopes = points.zipWithNext { from, to -> if (to.x > from.x) (to.y - from.y) / (to.x - from.x) else 0f }
        val tangents = points.indices.map { index ->
            if (index == 0) return@map slopes.firstOrNull() ?: 0f
            if (index >= slopes.size) return@map slopes.lastOrNull() ?: 0f
            val (before, after) = slopes[index - 1] to slopes[index]
            if (before * after > 0) 2 * before * after / (before + after) else 0f
        }
        for (index in 1 until points.size) {
            val (from, to) = points[index - 1] to points[index]
            val third = (to.x - from.x) / 3
            cubicTo(from.x + third, from.y + tangents[index - 1] * third, to.x - third, to.y - tangents[index] * third, to.x, to.y)
        }
    }
}

val PriceTrend.Direction.tint: Color
    @Composable @ReadOnlyComposable get() {
        val isDark = Vinarium.colors.isDark
        return when (this) {
            PriceTrend.Direction.UP -> Color(if (isDark) 0xFF4FD08F else 0xFF1D7A4C)
            PriceTrend.Direction.DOWN -> Color(if (isDark) 0xFFFF7D85 else 0xFFC03642)
            PriceTrend.Direction.FLAT -> Color(if (isDark) 0xFFA3A3AB else 0xFF6B6B72)
        }
    }
