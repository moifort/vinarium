package com.polyforms.vinarium.features.wines.components.organisms

import android.icu.text.ListFormatter
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeWineBackdrop
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.Thumbnail
import com.polyforms.vinarium.features.wines.WinesShowcase
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.molecules.LandscapeFill
import com.polyforms.vinarium.features.wines.components.molecules.LandscapeFraming
import com.polyforms.vinarium.features.wines.components.molecules.TiltedBottle
import com.polyforms.vinarium.features.wines.monthHeading
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.day

/** The dark ink of words over a light sky, in both appearances. */
private val ink = Color(0xFF1D1B1C)
private fun lift(opacity: Float) = Shadow(Color.Black.copy(alpha = opacity), Offset(0f, 2f), 4f)

/** A drink someone recommended, their words first. */
@Composable
fun AdviceCard(advice: WinesShowcase.Advice, portrait: Thumbnail?, modifier: Modifier = Modifier, onTapped: () -> Unit) {
    val colors = Vinarium.colors
    Box(modifier.height(158.dp).clip(RoundedCornerShape(20.dp)).plainClickable(onClick = onTapped)) {
        HomeWineBackdrop(advice.bottle.tint, square = true)
        TiltedBottle(advice.bottle, 222.dp, 56.dp, 92.dp)
        Column(Modifier.fillMaxSize().padding(start = 124.dp, top = 14.dp, end = 14.dp, bottom = 13.dp)) {
            if (advice.comment != null) {
                Text(
                    "« ${advice.comment} »", fontSize = 16.sp, lineHeight = 19.sp, fontWeight = FontWeight.Medium, letterSpacing = (-0.3).sp, color = colors.label,
                    maxLines = 3, overflow = TextOverflow.Ellipsis,
                )
                Spacer(Modifier.weight(1f))
                Text(advice.bottle.name, style = Vinarium.type.footnote, color = colors.label.copy(alpha = 0.86f), maxLines = 1, overflow = TextOverflow.Ellipsis)
            } else {
                Text(
                    advice.bottle.name, fontSize = 20.sp, lineHeight = 24.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.5).sp, color = colors.label,
                    maxLines = 3, overflow = TextOverflow.Ellipsis,
                )
                Spacer(Modifier.weight(1f))
            }
            advice.person?.let { person ->
                Row(Modifier.padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) {
                    CompanionAvatars(listOf(TastingCompanion(person, portrait)), 26.dp, Color.Transparent)
                    Text(person, fontSize = 14.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold, color = colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}

/** A drink opened around this day last year, in the landscape it comes from. */
@Composable
fun MemoryCard(memory: WinesShowcase.Memory, modifier: Modifier = Modifier, onTapped: () -> Unit) {
    BoxWithConstraints(modifier.height(172.dp).clip(RoundedCornerShape(20.dp)).plainClickable(onClick = onTapped)) {
        LandscapeFill(memory.bottle.landscape, framing = LandscapeFraming(1.15f, anchorX = 0f, anchorY = 0.83f), blursCaption = true)
        if (Vinarium.colors.isDark) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.25f)))
        TiltedBottle(memory.bottle, if (memory.bottle.beverageType == BeverageType.WINE) 316.dp else 292.dp, maxWidth - 56.dp, 86.dp)
        Column(Modifier.align(Alignment.BottomStart).padding(start = 16.dp, top = 13.dp, end = 104.dp, bottom = 13.dp)) {
            val lifted = TextStyle(color = Color.White, shadow = lift(0.28f))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(monthHeading(memory.date.day), fontSize = 13.sp, lineHeight = 16.sp, fontWeight = FontWeight.SemiBold, style = lifted, maxLines = 1)
                memory.rating?.let { rating ->
                    val spoken = L("Note : %lld sur %lld", rating, 5)
                    Row(Modifier.clearAndSetSemantics { contentDescription = spoken }) {
                        repeat(rating) { Icon(Symbol("star.fill"), null, Modifier.size(14.dp), tint = Color(0xFFFFD60A)) }
                    }
                }
            }
            Text(
                memory.bottle.name, Modifier.padding(top = 2.dp), fontSize = 20.sp, lineHeight = 24.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.5).sp, style = lifted,
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            if (memory.contacts.isNotEmpty()) {
                Text(L("Avec %@", ListFormatter.getInstance().format(memory.contacts)), fontSize = 15.sp, lineHeight = 18.sp, style = lifted, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

/** The places or the styles two by two, one above the other, on a single shelf. An odd last one takes both rows. */
fun LazyListScope.landscapeColumns(cards: List<WinesShowcase.Card>, onTapped: () -> Unit) {
    items(cards.chunked(2)) { pair ->
        Column(Modifier.width(160.dp).height(if (cards.size == 1) LANDSCAPE_ROW else LANDSCAPE_ROW * 2 + 12.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            for (card in pair) LandscapeCard(card, Modifier.weight(1f), onTapped)
        }
    }
}

private val LANDSCAPE_ROW = 132.dp

@Composable
private fun LandscapeCard(card: WinesShowcase.Card, modifier: Modifier, onTapped: () -> Unit) {
    val hasDarkSky = card is WinesShowcase.Card.Style && card.beverage == BeverageType.BEER && (card.subtype == BeverageSubtype.STOUT || card.subtype == BeverageSubtype.BRUNE)
    Box(modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).plainClickable(onClick = onTapped)) {
        LandscapeFill(remember(card) { card.landscape }, framing = framing(card))
        FittedText(
            card.name, TextStyle(if (hasDarkSky) Color.White else ink, 17.sp, FontWeight.Bold, letterSpacing = (-0.4).sp, lineHeight = 21.sp, shadow = if (hasDarkSky) lift(0.4f) else null),
            Modifier.padding(horizontal = 13.dp).padding(top = 11.dp), least = 0.75f,
        )
    }
}

/**
 * Some photographs have a tree or a roof where the name goes: those are zoomed, or turned round, onto
 * their open sky.
 */
private fun framing(card: WinesShowcase.Card): LandscapeFraming = when (card) {
    WinesShowcase.Card.Style(BeverageType.BEER, BeverageSubtype.AMBER) -> LandscapeFraming(1.46f, anchorX = 0f, anchorY = 0f, shiftY = -0.1f)
    WinesShowcase.Card.Style(BeverageType.BEER, BeverageSubtype.IPA) -> LandscapeFraming(1.48f, true, anchorY = 0f, shiftX = 0.24f, shiftY = -0.36f)
    WinesShowcase.Card.Style(BeverageType.BEER, BeverageSubtype.TRIPLE) -> LandscapeFraming(1.44f, true, anchorY = 0f, shiftX = 0.22f, shiftY = -0.16f)
    WinesShowcase.Card.Style(BeverageType.SPIRIT, BeverageSubtype.GIN) -> LandscapeFraming(1.28f, true, anchorY = 0f, shiftX = 0.14f, shiftY = -0.1f)
    else -> LandscapeFraming(anchorY = 0f)
}

/** A kind of drink: its bottle and its glass where they come from. The blur under the name is part of the picture. */
@Composable
fun KindCard(kind: WinesShowcase.Kind, onTapped: () -> Unit) {
    Box(Modifier.size(112.dp, 150.dp).clip(RoundedCornerShape(18.dp)).plainClickable(onClick = onTapped)) {
        LandscapeFill(BeverageArtwork.Landscape("type-${kind.id}.webp", "#D9B48A", "#2A2016"))
        FittedText(
            kind.label, TextStyle(Color.White, 14.sp, FontWeight.Bold, letterSpacing = (-0.3).sp, lineHeight = 17.sp, shadow = lift(0.35f)),
            Modifier.align(Alignment.BottomStart).padding(10.dp), least = 0.75f,
        )
    }
}

@Preview(showBackground = true)
@Composable
private fun WineShelfCardsPreview() = PreviewSurface {
    val showcase = WinesShowcaseFixtures.wine
    Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        KindCard(WinesShowcase.Kind.RED) {}
        AdviceCard(showcase.recommended[0], null, Modifier.width(300.dp)) {}
        MemoryCard(showcase.yearAgo[0], Modifier.width(306.dp)) {}
        LazyRow { landscapeColumns(showcase.sections[0].cards) {} }
    }
}
