package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import kotlin.math.roundToInt

/**
 * Turns a row of equally sized stars into a rating control: a tap picks the star under the finger, the
 * one already chosen clears the rating, and a slide across the row follows the finger, past the first
 * star to none. `onPreview` receives the star under a sliding finger, null once it lifts; `onCommit`
 * the final rating, once per gesture. Sideways only: a scroll that starts on the stars moves the page.
 */
@Composable
fun Modifier.starRatingInput(rating: Int, total: Int = 5, onPreview: (Int?) -> Unit, onCommit: (Int) -> Unit): Modifier {
    val current by rememberUpdatedState(rating)
    val preview by rememberUpdatedState(onPreview)
    val commit by rememberUpdatedState(onCommit)
    val label = L("Note : %lld sur %lld", rating, total)
    return this
        .pointerInput(total) {
            detectTapGestures { tap ->
                val star = starAt(tap.x, size.width, total)
                commit(if (star == current) 0 else star)
            }
        }
        .pointerInput(total) {
            var x = 0f
            fun slid() = if (x < 0) 0 else starAt(x, size.width, total)
            detectHorizontalDragGestures(
                onDragStart = { x = it.x },
                onDragEnd = {
                    preview(null)
                    commit(slid())
                },
                onDragCancel = { preview(null) },
            ) { change, _ ->
                change.consume()
                x = change.position.x
                preview(slid())
            }
        }
        .clearAndSetSemantics {
            contentDescription = label
            progressBarRangeInfo = ProgressBarRangeInfo(rating.toFloat(), 0f..total.toFloat(), total - 1)
            setProgress { target ->
                commit(target.roundToInt().coerceIn(0, total))
                true
            }
        }
}

/** Clamped to the row: past either end, the first or the last star. */
private fun starAt(x: Float, width: Int, total: Int): Int = ((x / (width / total.toFloat())).toInt() + 1).coerceIn(1, total)

/** Five large stars across a form, to be set. */
@Composable
fun InteractiveStarRating(rating: Int, modifier: Modifier = Modifier, onRate: (Int) -> Unit) {
    var slid by remember { mutableStateOf<Int?>(null) }
    val shown = slid ?: rating
    Box(modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        Row(Modifier.starRatingInput(rating, onPreview = { slid = it }, onCommit = onRate)) {
            for (star in 1..5) Box(Modifier.size(46.dp, 44.dp), contentAlignment = Alignment.Center) {
                Icon(Symbol(if (star <= shown) "star.fill" else "star"), null, Modifier.size(35.dp), tint = if (star <= shown) Vinarium.colors.yellow else Vinarium.colors.gray.copy(alpha = 0.5f))
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun InteractiveStarRatingPreview() = PreviewSurface { InteractiveStarRating(3, Modifier.padding(16.dp)) {} }
