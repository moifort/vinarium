package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.glass

/**
 * What a bottle is, in a dot: the wine's colour, or the first letter of the type of a drink that is
 * not wine.
 */
@Composable
fun BeverageBadge(type: BeverageType, color: WineColor?, modifier: Modifier = Modifier) {
    val label = color?.label ?: type.label
    Box(
        modifier.size(14.dp).background(color?.displayColor ?: type.displayColor, CircleShape)
            .border(0.5.dp, Vinarium.colors.label.copy(alpha = 0.15f), CircleShape)
            .clearAndSetSemantics { contentDescription = label },
        contentAlignment = Alignment.Center,
    ) {
        if (color == null) Text(type.initial, fontSize = 9.sp, lineHeight = 9.sp, fontWeight = FontWeight.Bold, color = Color.White)
    }
}

/** A rating read, never set: five small stars. */
@Composable
fun StarRatingView(rating: Int, modifier: Modifier = Modifier, total: Int = 5, size: Dp = 15.dp) {
    val label = L("Note : %lld sur %lld", rating, total)
    Row(modifier.clearAndSetSemantics { contentDescription = label }, horizontalArrangement = Arrangement.spacedBy((-1).dp)) {
        for (star in 1..total) {
            Icon(
                Symbol(if (star <= rating) "star.fill" else "star"), null, Modifier.size(size),
                tint = if (star <= rating) Vinarium.colors.yellow else Vinarium.colors.gray.copy(alpha = 0.3f),
            )
        }
    }
}

/** A disclosure mark that stays legible over a map as well as a plain tile. */
@Composable
fun TileChevron(modifier: Modifier = Modifier) {
    Box(modifier.size(23.dp).glass(), contentAlignment = Alignment.Center) {
        Icon(Symbol("chevron.right"), null, Modifier.size(15.dp), tint = Vinarium.colors.label)
    }
}

/** The producer set above a wine's name in every list that shows wines. */
@Composable
fun ProducerOverline(producer: String, modifier: Modifier = Modifier) =
    Text(producer, modifier, style = Vinarium.type.subheadline.copy(fontSize = 14.sp, lineHeight = 17.sp), color = Vinarium.colors.secondaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis)

/** A wooden wine crate seen from the front, drawn on a 24 point grid: no symbol shows one. */
@Composable
fun WineCrateIcon(modifier: Modifier = Modifier, tint: Color = Vinarium.colors.label) {
    Canvas(modifier.size(24.dp)) {
        val unit = size.minDimension / 24
        val stroke = Stroke(1.5f * unit, cap = StrokeCap.Round, join = StrokeJoin.Round)
        val crate = Path().apply {
            addRect(Rect(Offset(3f, 7.5f) * unit, Size(18f, 11.5f) * unit))
            for (y in listOf(11.3f, 15.2f)) { moveTo(3 * unit, y * unit); lineTo(21 * unit, y * unit) }
            for (x in listOf(6f, 18f)) { moveTo(x * unit, 7.5f * unit); lineTo(x * unit, 19 * unit) }
        }
        drawPath(crate, tint, style = stroke)
    }
}

/** Says that bottles come in a wine case, in the colour of its wood; `bottles` once they stand in a cellar. */
@Composable
fun CaseTag(count: Int = 1, bottles: Int? = null, modifier: Modifier = Modifier) = CaseLabel(
    when {
        count > 1 && bottles != null -> L("%lld caisses, %lld", count, bottles)
        count > 1 -> L("%lld caisses", count)
        bottles != null -> L("Caisse de %lld", bottles)
        else -> L("Caisse")
    },
    modifier,
)

@Composable
fun CaseLabel(text: String, modifier: Modifier = Modifier) {
    val isDark = Vinarium.colors.isDark
    Box(
        modifier.heightIn(min = 20.dp).background(if (isDark) Color(0xFF3F2E1C) else Color(0xFFF1E2CD), RoundedCornerShape(6.dp)).padding(horizontal = 7.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text, style = Vinarium.type.caption.copy(fontWeight = FontWeight.SemiBold), color = if (isDark) Color(0xFFF0C792) else Color(0xFF75491B),
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}

@Preview(showBackground = true)
@Composable
private fun WineMarksPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            BeverageBadge(BeverageType.WINE, WineColor.RED)
            BeverageBadge(BeverageType.BEER, null)
            StarRatingView(4)
            TileChevron()
            WineCrateIcon()
        }
        ProducerOverline("Château Margaux")
        CaseTag(2, 12)
    }
}
