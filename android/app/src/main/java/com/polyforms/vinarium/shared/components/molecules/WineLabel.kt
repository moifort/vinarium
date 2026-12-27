package com.polyforms.vinarium.shared.components.molecules

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.Fonts

private val paper = Color(0xFFF2EBD9)
private val ink = Color(0xFF4A0D1A)
private val gold = Color(0xFFB89140)

/**
 * The opening's label: Vinarium dressed as a domaine's own, on cream paper framed in a double gold
 * rule. Its words stay French in every language, as on any bottle of French wine: it is a picture.
 */
@Composable
fun WineLabel(vintage: Int) {
    Column(
        Modifier.width(280.dp).shadow(24.dp).background(paper)
            .drawBehind {
                for ((inset, width, color) in listOf(Triple(7.dp, 1.5.dp, gold), Triple(11.dp, 0.5.dp, gold.copy(alpha = 0.7f)))) {
                    val edge = inset.toPx() + width.toPx() / 2
                    drawRect(color, Offset(edge, edge), Size(size.width - 2 * edge, size.height - 2 * edge), style = Stroke(width.toPx()))
                }
            }
            .padding(horizontal = 22.dp, vertical = 36.4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Line("GRAND VIN", 10.5f, ink.copy(alpha = 0.7f), tracking = 1.6f)
        Line("Domaine", 15f, ink.copy(alpha = 0.8f), Modifier.padding(top = 19.6.dp), isItalic = true)
        Line("VINARIUM", 34f, ink, tracking = 3f)
        Line("Appellation Cave Contrôlée", 13f, ink.copy(alpha = 0.75f), Modifier.padding(top = 8.4.dp), isItalic = true)
        Row(Modifier.padding(vertical = 16.8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp, 0.75.dp).background(gold))
            Box(Modifier.size(5.dp).rotate(45f).background(gold))
            Box(Modifier.size(40.dp, 0.75.dp).background(gold))
        }
        Line("$vintage", 30f, gold, tracking = 5f)
        Line("MIS EN BOUTEILLE AU DOMAINE", 10.5f, ink.copy(alpha = 0.7f), Modifier.padding(top = 19.6.dp), tracking = 1.6f)
        Line("75 cl · 13,5 % vol.", 12f, ink.copy(alpha = 0.6f), Modifier.padding(top = 5.6.dp))
    }
}

@Composable
private fun Line(text: String, points: Float, color: Color, modifier: Modifier = Modifier, tracking: Float = 0f, isItalic: Boolean = false) {
    // A picture keeps its size, whatever the text size asked for.
    val size = with(LocalDensity.current) { points.dp.toSp() }
    val spacing = with(LocalDensity.current) { tracking.dp.toSp() }
    Text(
        text,
        modifier,
        color = color,
        maxLines = 1,
        softWrap = false,
        style = TextStyle(fontFamily = Fonts.didot, fontSize = size, letterSpacing = spacing, fontStyle = if (isItalic) FontStyle.Italic else FontStyle.Normal),
    )
}

@Preview
@Composable
private fun WineLabelPreview() = PreviewSurface(dark = true) { Box(Modifier.padding(40.dp)) { WineLabel(2026) } }
