package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.Vinarium
import kotlin.math.max
import kotlin.math.min

/**
 * A cellar drawn small, one dot per slot, the bottle's own slot lit and ringed: where the bottle
 * stands at a glance, in the ink of the words it sits beside (`CellarSlotMap.swift`). A large cellar
 * shrinks its dots to keep the same room.
 */
@Composable
fun CellarSlotMap(
    rows: Int,
    cols: Int,
    /** The lit slot, counted from zero; outside the grid, no dot is lit. */
    row: Int,
    col: Int,
    ink: Color,
    height: Dp,
    modifier: Modifier = Modifier,
    isDark: Boolean = Vinarium.colors.isDark,
) {
    val step = min(12f, min(66 / (cols - 0.4f), height.value / (rows - 0.4f)))
    val dot = step * 0.6f
    // Keep the entire ring inside the canvas, including on the outermost slots.
    val rim = 2f
    val width = ((cols - 1) * step + dot + 2 * rim).dp
    Canvas(modifier.size(width, height + (2 * rim).dp).clearAndSetSemantics {}) {
        val unit = density
        val rowStep = (height.value - dot) / max(rows - 1, 1)
        val top = rim + if (rows == 1) (height.value - dot) / 2 else 0f
        fun center(r: Int, c: Int) = Offset(rim + c * step + dot / 2, top + r * rowStep + dot / 2) * unit
        for (r in 0 until rows) for (c in 0 until cols) if (r != row || c != col) drawCircle(ink.copy(alpha = 0.35f), dot / 2 * unit, center(r, c))
        if (row !in 0 until rows || col !in 0 until cols) return@Canvas
        val lit = center(row, col)
        val deep = Color(0xFF921D43)
        drawCircle(if (isDark) Color.White else deep, (dot / 2 + rim) * unit, lit)
        drawCircle(if (isDark) Color(0xFF962447) else Color.White, (dot / 2 + 1) * unit, lit)
        drawCircle(if (isDark) Color.White else deep, dot / 2 * unit, lit)
    }
}

@Preview(showBackground = true)
@Composable
private fun CellarSlotMapPreview() = PreviewSurface { CellarSlotMap(5, 6, 1, 3, Vinarium.colors.label, 44.dp, Modifier.padding(16.dp)) }
