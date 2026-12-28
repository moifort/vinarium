package com.polyforms.vinarium.features.cellar.components.molecules

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveSearchTag
import com.polyforms.vinarium.features.cellar.DrinkKind
import com.polyforms.vinarium.features.cellar.MomentKind
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * A tag of the cave's search, told apart by its shape: a drink is a capsule in its colour, a moment to
 * open a notched ribbon with its icon, a place the outlined slot tag used everywhere else
 * (`CaveSearchTagLabel.swift`).
 */
@Composable
fun CaveSearchTagLabel(tag: CaveSearchTag, modifier: Modifier = Modifier, /** Chosen by a first press on delete, before a second one removes it. */ isSelected: Boolean = false) {
    val words = TextStyle(fontSize = 14.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.2).sp)
    val name = tag.name
    val ring = Vinarium.colors.accent
    val corner = if (tag is CaveSearchTag.Drink) 16.dp else 7.dp
    Box(
        modifier.clearAndSetSemantics { contentDescription = name }.drawWithContent {
            drawContent()
            if (isSelected) {
                val out = 2.dp.toPx()
                drawRoundRect(ring, Offset(-out, -out), Size(size.width + 2 * out, size.height + 2 * out), CornerRadius(corner.toPx()), Stroke(2.dp.toPx()))
            }
        },
    ) {
        when (tag) {
            is CaveSearchTag.Drink -> {
                val isSparkling = tag.kind == DrinkKind.SPARKLING
                Box(
                    Modifier.heightIn(min = 26.dp).background(tag.kind.fill, CircleShape)
                        .then(if (isSparkling) Modifier.drawBehind { bubbles() }.border(1.dp, Color(0xFFD9C98F), CircleShape) else Modifier).padding(horizontal = 11.dp),
                    contentAlignment = Alignment.Center,
                ) { Text(tag.kind.label, style = words, color = tag.kind.ink, maxLines = 1) }
            }
            is CaveSearchTag.Moment -> Row(
                Modifier.heightIn(min = 26.dp).background(tag.kind.fill, Ribbon).padding(start = 8.dp, end = 15.dp),
                Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
            ) {
                Icon(Symbol(tag.kind.symbol), null, Modifier.size(14.dp), tint = Color.White)
                Text(tag.kind.label, style = words, color = Color.White, maxLines = 1)
            }
            is CaveSearchTag.Place -> SlotTag(BottlePlace.Slot(tag.position), size = SlotTagSize.LARGE, ink = Vinarium.colors.planLit)
        }
    }
}

/** Cut in a V on the right, as a ribbon's end. */
private object Ribbon : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val (radius, notch) = with(density) { 4.dp.toPx() to 7.dp.toPx() }
        return Outline.Generic(Path().apply {
            moveTo(0f, radius)
            quadraticTo(0f, 0f, radius, 0f)
            lineTo(size.width, 0f)
            lineTo(size.width - notch, size.height / 2)
            lineTo(size.width, size.height)
            lineTo(radius, size.height)
            quadraticTo(0f, size.height, 0f, size.height - radius)
            close()
        })
    }
}

/** What sets a sparkling wine's pale capsule apart from a white's: x, y, then the bubble's width. */
private val spots = listOf(
    Triple(0.07f, 0.68f, 3.5f), Triple(0.13f, 0.30f, 2.5f), Triple(0.30f, 0.86f, 2.5f), Triple(0.55f, 0.12f, 2.5f),
    Triple(0.74f, 0.88f, 3f), Triple(0.88f, 0.28f, 3.5f), Triple(0.94f, 0.62f, 2.5f),
)

private fun DrawScope.bubbles() {
    for ((x, y, width) in spots) drawCircle(Color(0xFFB8963E), width.dp.toPx() / 2, Offset(x * size.width, y * size.height), style = Stroke(0.9.dp.toPx()))
}

/** The same in both appearances: it is the drink's own colour. */
internal val DrinkKind.fill: Color
    get() = when (this) {
        DrinkKind.RED -> Color(0xFF97203C)
        DrinkKind.WHITE -> Color(0xFFE8D58C)
        DrinkKind.ROSE -> Color(0xFFF3AB99)
        DrinkKind.SPARKLING -> Color(0xFFF6EFD2)
        DrinkKind.SPIRIT -> Color(0xFF7A4A22)
        DrinkKind.WHISKY -> Color(0xFFA35C22)
        DrinkKind.RUM -> Color(0xFF5F2F18)
        DrinkKind.GIN -> Color(0xFFBFE0E2)
        DrinkKind.VODKA -> Color(0xFFD5DEE6)
        DrinkKind.COGNAC -> Color(0xFF8E4317)
        DrinkKind.ARMAGNAC -> Color(0xFF74391F)
        DrinkKind.TEQUILA -> Color(0xFFD8C46A)
        DrinkKind.LIQUEUR -> Color(0xFF7B3558)
        DrinkKind.EAU_DE_VIE -> Color(0xFFD3E0D2)
        DrinkKind.BEER -> Color(0xFFEDB83B)
        DrinkKind.SAKE -> Color(0xFFD9D9C7)
        DrinkKind.CIDER -> Color(0xFF9EBF38)
    }

private val DrinkKind.ink: Color
    get() = when (this) {
        DrinkKind.RED, DrinkKind.SPIRIT, DrinkKind.WHISKY, DrinkKind.RUM, DrinkKind.COGNAC, DrinkKind.ARMAGNAC, DrinkKind.LIQUEUR -> Color.White
        DrinkKind.ROSE -> Color(0xFF4C1A0E)
        else -> Color(0xFF33290A)
    }

internal val MomentKind.symbol: String
    get() = when (this) {
        MomentKind.READY -> "wineglass.fill"
        MomentKind.SOON -> "hourglass.bottomhalf.filled"
        MomentKind.KEEP -> "lock.fill"
    }

private val MomentKind.fill: Color
    get() = when (this) {
        MomentKind.READY -> Color(0xFF1D7A49)
        MomentKind.SOON -> Color(0xFFB65500)
        MomentKind.KEEP -> Color(0xFF4D5689)
    }

@OptIn(ExperimentalLayoutApi::class)
@Preview(showBackground = true)
@Composable
private fun CaveSearchTagLabelPreview() = PreviewSurface {
    FlowRow(Modifier.padding(16.dp), Arrangement.spacedBy(8.dp), Arrangement.spacedBy(8.dp)) {
        for (kind in DrinkKind.entries) CaveSearchTagLabel(CaveSearchTag.Drink(kind))
        for (kind in MomentKind.entries) CaveSearchTagLabel(CaveSearchTag.Moment(kind))
        CaveSearchTagLabel(CaveSearchTag.Place("A"))
        CaveSearchTagLabel(CaveSearchTag.Place("A", 2), isSelected = true)
    }
}
