package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.graphql.type.Cellar
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.components.styles.Vinarium

enum class SlotTagSize { REGULAR, COMPACT, /** Tighter still, for a row of a reserve's runs that must hold three. */ DENSE, /** Tall enough to be tapped. */ LARGE }

/** A slot shared by the home's journal, the wine's page and the cellar (`HomeWinePosition`): its row, a hairline, its column. */
@Composable
fun SlotTag(place: BottlePlace, modifier: Modifier = Modifier, size: SlotTagSize = SlotTagSize.REGULAR, ink: Color = Vinarium.colors.label, cellarID: String? = null) {
    if (place is BottlePlace.Cellar) {
        CellarTag(place.text, cellarID, modifier, large = size == SlotTagSize.LARGE)
        return
    }
    val slot = place.text
    val row = slot.takeWhile(Char::isLetter)
    val column = slot.drop(row.length)
    val isLarge = size == SlotTagSize.LARGE
    val isSmall = size == SlotTagSize.COMPACT || size == SlotTagSize.DENSE
    val font = if (isLarge) 14.sp else if (isSmall) 11.sp else 13.sp
    val words = TextStyle(fontSize = font, lineHeight = font * 1.2f, fontWeight = FontWeight.Medium, fontFamily = FontFamily.Monospace, color = ink)
    val spoken = place.spoken
    Row(
        modifier.border(1.dp, ink.copy(alpha = ink.alpha * 0.56f), RoundedCornerShape(4.dp))
            .defaultMinSize(minWidth = if (isLarge) 28.dp else if (size == SlotTagSize.DENSE) 0.dp else if (isSmall) 34.dp else 40.dp, minHeight = if (isLarge) 26.dp else 20.dp)
            .padding(horizontal = if (isLarge) 6.dp else if (size == SlotTagSize.DENSE) 3.dp else 4.dp)
            .clearAndSetSemantics { contentDescription = spoken },
        horizontalArrangement = Arrangement.spacedBy(if (isLarge) 4.dp else 2.5.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // A run of neighbours ("C08–10") reads like a single slot.
        if (row.isNotEmpty() && column.firstOrNull()?.isDigit() == true && column.all { it.isDigit() || it == '–' }) {
            Text(row, style = words.copy(fontWeight = FontWeight.Bold), maxLines = 1)
            Box(Modifier.size(1.dp, if (isLarge) 12.dp else if (isSmall) 9.dp else 11.dp).background(ink.copy(alpha = ink.alpha * 0.38f)))
            Text(if (column.length == 1) "0$column" else column, style = words, maxLines = 1)
        } else {
            Text(slot, style = if (column.isEmpty() && row.length == 1) words.copy(fontWeight = FontWeight.Bold) else words, maxLines = 1)
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun SlotTagPreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        SlotTagSize.entries.forEach { SlotTag(BottlePlace.Slot("A1"), size = it) }
        SlotTag(BottlePlace.Slot("C08–10"), size = SlotTagSize.DENSE)
    }
}
