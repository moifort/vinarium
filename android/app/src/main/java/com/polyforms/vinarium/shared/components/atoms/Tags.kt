package com.polyforms.vinarium.shared.components.atoms

import com.polyforms.vinarium.shared.Money
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.CellarTagPalette
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The household member behind a bottle or a move. Only for the others: what you did yourself needs no name. */
@Composable
fun MemberBadge(name: String, modifier: Modifier = Modifier) = PersonTag(name, modifier, icon = 10.dp, style = Vinarium.type.caption2, ink = Vinarium.colors.secondaryLabel)

/** [MemberBadge] drawn to stand beside [CellarTag] and the slot. */
@Composable
fun MemberTag(name: String, modifier: Modifier = Modifier) = PersonTag(name, modifier.heightIn(min = 20.dp), icon = 11.dp, style = tagStyle, ink = Vinarium.colors.label)

private val tagStyle = TextStyle(fontSize = 12.sp, lineHeight = 15.sp, fontWeight = FontWeight.Medium)

@Composable
private fun PersonTag(name: String, modifier: Modifier, icon: Dp, style: TextStyle, ink: Color) {
    Row(
        modifier.background(Vinarium.colors.gray.copy(alpha = 0.18f), RoundedCornerShape(4.dp)).padding(horizontal = 5.5.dp, vertical = 2.dp),
        horizontalArrangement = Arrangement.spacedBy(3.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Symbol("person.fill"), null, Modifier.size(icon), tint = Vinarium.colors.secondaryLabel)
        Text(name, style = style, color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** The same ticket marks a named cellar in the journal, on the home and in a wine's history. */
@Composable
fun CellarTag(name: String, cellarID: String? = null, modifier: Modifier = Modifier, /** Beside a slot's large tag. */ large: Boolean = false) {
    val color = remember(name, cellarID, CellarTagPalette.cellars) { CellarTagPalette.color(cellarID, name) }
    val tip = if (large) 11.dp else 8.5.dp
    Row(
        modifier.height(if (large) 26.dp else 20.dp).background(color, TicketShape(tip, 3.5.dp))
            .padding(start = tip, end = if (large) 8.dp else 6.5.dp),
        horizontalArrangement = Arrangement.spacedBy(if (large) 5.dp else 4.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(if (large) 4.dp else 3.6.dp).background(Color.White, CircleShape))
        Text(
            name, fontSize = if (large) 14.sp else 12.sp, lineHeight = if (large) 18.sp else 15.sp, color = Color.White, maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

/** Pointed on the left, its right corners rounded. */
data class TicketShape(private val point: Dp, private val radius: Dp) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val tip = with(density) { point.toPx() }
        val r = with(density) { radius.toPx() }
        return Outline.Generic(Path().apply {
            moveTo(0f, size.height / 2)
            lineTo(tip, 0f)
            lineTo(size.width - r, 0f)
            quadraticTo(size.width, 0f, size.width, r)
            lineTo(size.width, size.height - r)
            quadraticTo(size.width, size.height, size.width - r, size.height)
            lineTo(tip, size.height)
            close()
        })
    }
}

/**
 * The red tag that runs off a wine card's right edge: a price, or a word or a count. The card pins it
 * to its trailing edge, without a margin. Compact, it is a small label set off the edge beside a slot's tag.
 */
@Composable
fun PriceTag(content: PriceTagContent, modifier: Modifier = Modifier, compact: Boolean = false) {
    val isPointed = content is PriceTagContent.Price
    val shape = if (isPointed) TicketShape(if (compact) 8.dp else 10.dp, if (compact) 4.dp else 0.dp)
    else RoundedCornerShape(topStart = 5.dp, bottomStart = 5.dp)
    val spoken = (content as? PriceTagContent.Count)?.let { L("%lld bouteilles en cave", it.count) }
    Row(
        modifier.heightIn(min = if (compact) 20.dp else 0.dp).clip(shape).background(Color(0xFFBD1837))
            // The band runs off the card's edge and turns around it: its end darkens as it bends away.
            .drawWithContent {
                if (!compact) {
                    drawRect(Brush.horizontalGradient(listOf(Color.Transparent, Color.Black.copy(alpha = 0.3f)), size.width - 6.dp.toPx(), size.width), Offset(size.width - 6.dp.toPx(), 0f))
                }
                drawContent()
            }
            .padding(
                start = if (compact) 9.dp else if (isPointed) 10.dp else 7.dp, end = if (compact) 6.dp else 10.dp,
                top = if (compact) 0.dp else 3.5.dp, bottom = if (compact) 0.dp else 3.5.dp,
            )
            .then(if (spoken != null) Modifier.clearAndSetSemantics { contentDescription = spoken } else Modifier),
        horizontalArrangement = Arrangement.spacedBy(if (compact) 4.dp else 5.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        if (isPointed) Box(Modifier.size(if (compact) 3.5.dp else 4.dp).background(Color.White, CircleShape))
        Text(
            when (content) {
                // The currency sign sits against the figure: the space before it is dropped.
                is PriceTagContent.Price -> Money.glue(content.text)
                is PriceTagContent.Label -> content.text
                is PriceTagContent.Count -> "× ${content.count}"
            }.uppercase(),
            fontSize = if (compact) 11.5.sp else 13.sp, lineHeight = if (compact) 14.sp else 18.sp, fontWeight = FontWeight.SemiBold,
            color = Color.White, maxLines = 1,
        )
    }
}

sealed interface PriceTagContent {
    /** Pointed on the left, with a price already formatted ("26 €"). */
    data class Price(val text: String) : PriceTagContent

    /** A word, when there is no price ("Chercher"). */
    data class Label(val text: String) : PriceTagContent

    /** How many bottles of the wine stand in the cellar ("× 9"). */
    data class Count(val count: Int) : PriceTagContent
}

/** A short state in a thin outline, in capitals: the home's "PRÊT À DÉGUSTER". */
@Composable
fun OutlinedTag(text: String, ink: Color, modifier: Modifier = Modifier, ground: Color = Color.Transparent) {
    Text(
        text.uppercase(),
        modifier.background(ground, RoundedCornerShape(3.dp)).border(1.dp, ink.copy(alpha = 0.75f), RoundedCornerShape(3.dp))
            .padding(horizontal = 4.dp, vertical = 1.dp).semantics { contentDescription = text },
        fontSize = 11.sp, lineHeight = 14.sp, fontWeight = FontWeight.Bold, color = ink, maxLines = 1,
    )
}

/** A bottle's slot in monospaced bold on a solid plate, like the enamel plate on a rack. */
@Composable
fun LocationPlate(position: String, modifier: Modifier = Modifier, /** Read out by TalkBack only. */ cellarName: String? = null) {
    val spoken = L("Position %@", listOfNotNull(cellarName, position).joinToString(" · "))
    Text(
        position,
        modifier.background(Color.White, RoundedCornerShape(4.dp)).padding(horizontal = 5.dp, vertical = 1.dp).clearAndSetSemantics { contentDescription = spoken },
        fontSize = 13.sp, lineHeight = 16.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace, color = Color.Black, maxLines = 1,
    )
}

/** One line whatever it holds: with several cellars the slot carries its cellar's name. */
@Composable
fun PositionBadge(place: BottlePlace, modifier: Modifier = Modifier) = Text(
    place.text,
    modifier.background(Vinarium.colors.fill, RoundedCornerShape(6.dp)).padding(horizontal = 8.dp, vertical = 4.dp),
    style = if (place is BottlePlace.Slot) Vinarium.type.subheadline.copy(fontFamily = FontFamily.Monospace) else Vinarium.type.subheadline,
    color = Vinarium.colors.secondaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis,
)

@Preview(showBackground = true)
@Composable
private fun TagsPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { MemberBadge("Camille"); MemberTag("Camille") }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { CellarTag("Garage", "1"); CellarTag("Cave du bas", "2", large = true) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            PriceTag(PriceTagContent.Price("26 €"))
            PriceTag(PriceTagContent.Price("250 €"), compact = true)
            PriceTag(PriceTagContent.Count(9))
        }
        OutlinedTag("Prêt à déguster", Vinarium.colors.accent)
        LocationPlate("B04")
        PositionBadge(BottlePlace.Slot("Garage · B4"))
    }
}
