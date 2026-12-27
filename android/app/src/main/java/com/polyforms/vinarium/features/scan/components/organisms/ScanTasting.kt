package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.ScanFixtures
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.components.molecules.LandscapeFill
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.compactDay
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.platform.DateChoice
import java.time.Instant
import java.time.LocalDate

/** What was thought of the bottle, written straight on a card over its own landscape (`ScanTastingCard.swift`). */
@Composable
fun ScanTastingCard(notes: String, landscape: BeverageArtwork.Landscape?, modifier: Modifier = Modifier, onChange: (String) -> Unit) {
    val isDark = Vinarium.colors.isDark
    val hint = L("Mes impressions")
    val ground = if (isDark) listOf(Color(0xFF341C26), Color(0xFF27161D)) else listOf(Color(0xFFFBF2F5), Color(0xFFF7E6EA))
    BasicTextField(
        notes, onChange, modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).semantics { contentDescription = hint },
        textStyle = Vinarium.type.body.copy(color = Vinarium.colors.label), cursorBrush = SolidColor(Vinarium.colors.wineInk), minLines = 2, maxLines = 8,
        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
        decorationBox = { field ->
            Box(Modifier.background(Brush.linearGradient(ground))) {
                LandscapeFill(landscape, Modifier.matchParentSize().washed(isDark))
                Box(Modifier.padding(16.dp)) {
                    if (notes.isEmpty()) Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                        val ink = if (isDark) Color(0xFFD2AEBA) else Color(0xFF805765)
                        Icon(Symbol("pencil"), null, Modifier.padding(top = 1.dp).size(19.dp), tint = ink)
                        Text(L("Qu'en as-tu pensé ?"), style = Vinarium.type.body, color = ink)
                    }
                    field()
                }
            }
        },
    )
}

/** The landscape in one faint tone, rising from the foot of a card. */
private fun Modifier.washed(isDark: Boolean) = graphicsLayer {
    compositingStrategy = CompositingStrategy.Offscreen
    alpha = if (isDark) 0.35f else 0.27f
    blendMode = if (isDark) BlendMode.Screen else BlendMode.Multiply
    colorFilter = ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(0f) })
}.drawWithContent {
    drawContent()
    drawRect(Brush.verticalGradient(0.25f to Color.Transparent, 1f to Color.Black), blendMode = BlendMode.DstIn)
}

/** The day the bottle was tasted, beside the title of its tasting: a tap opens the calendar. */
@Composable
fun ScanTastingDate(date: Instant, modifier: Modifier = Modifier, onChange: (Instant) -> Unit) = DateChoice(date, onChange) { open ->
    val hint = L("Dégustée le")
    Row(modifier.plainClickable(onClickLabel = hint, onClick = open), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
        Icon(Symbol("calendar"), null, Modifier.size(18.dp), tint = Vinarium.colors.wineInk)
        Text(if (date.day == LocalDate.now()) L("Aujourd'hui") else date.day.compactDay, style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.Medium), color = Vinarium.colors.wineInk, maxLines = 1)
    }
}

@Preview
@Composable
private fun ScanTastingPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), Arrangement.spacedBy(16.dp)) {
        ScanTastingDate(Instant.now()) {}
        ScanTastingCard("", WineDetailContent.Hero.of(ScanFixtures.tasted.look(null)).photo) {}
        ScanTastingCard(ScanFixtures.tasted.tastingNotes, null) {}
    }
}
