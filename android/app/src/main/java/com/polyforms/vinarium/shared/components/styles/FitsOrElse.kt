package com.polyforms.vinarium.shared.components.styles

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.SubcomposeLayout
import androidx.compose.ui.layout.layout
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import kotlinx.coroutines.flow.map

private enum class Slot { PROBE, CONTENT }

/**
 * Whether `probe` stands at its own width in the room given, answered to `content`: words where they
 * fit, icons alone where they do not, whatever the phone and the text size. `probe` is measured and
 * never drawn, so it draws a row's looks and holds none of its state.
 */
@Composable
fun FitsOrElse(probe: @Composable () -> Unit, modifier: Modifier = Modifier, content: @Composable (fits: Boolean) -> Unit) {
    SubcomposeLayout(modifier) { constraints ->
        val wanted = subcompose(Slot.PROBE, probe).maxOfOrNull { it.measure(Constraints()).width } ?: 0
        val placed = subcompose(Slot.CONTENT) { content(wanted <= constraints.maxWidth) }.map { it.measure(constraints) }
        layout(placed.maxOfOrNull { it.width } ?: 0, placed.maxOfOrNull { it.height } ?: 0) {
            placed.forEach { it.place(0, 0) }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun FitsOrElsePreview() = PreviewSurface {
    Column {
        for (room in listOf(120.dp, 60.dp)) {
            FitsOrElse({ Box(Modifier.size(100.dp, 20.dp)) }, Modifier.width(room)) { fits ->
                Box(Modifier.size(if (fits) 100.dp else 20.dp, 20.dp).background(Color.Blue))
            }
        }
    }
}
