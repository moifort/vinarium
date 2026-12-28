package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.PlaceLabel
import com.polyforms.vinarium.shared.components.atoms.TileChevron
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/**
 * The tasting place: half a row or a whole one, its pin over a quiet drawn ground once it is located.
 * The street map itself opens in the phone's own map app, which needs no key and no third-party tiles.
 */
@Composable
fun PlaceTile(placeName: String?, place: TastingPlace?, modifier: Modifier = Modifier, isWide: Boolean = false, canEdit: Boolean = true, onClick: () -> Unit) {
    val colors = Vinarium.colors
    val isActive = canEdit || place != null
    val name = placeName?.ifEmpty { null } ?: place?.coordinates.orEmpty()
    val label = L("Lieu de dégustation")
    Box(
        modifier.clip(RoundedCornerShape(19.dp)).background(colors.secondaryBackground).defaultMinSize(minHeight = 112.dp)
            .then(if (isActive) Modifier.plainClickable(onClick = onClick) else Modifier)
            .clearAndSetSemantics { contentDescription = "$label, $name" },
    ) {
        if (place != null) PlaceGround(place, Modifier.matchParentSize(), pin = Offset(0.5f, 0.42f))
        else Icon(Symbol("place.fill"), null, Modifier.padding(start = if (isWide) 17.dp else 14.dp, top = 13.dp).size(24.dp), tint = colors.wineInk)
        if (isActive) TileChevron(Modifier.align(Alignment.TopEnd).padding(13.dp))
        Text(
            // The city, else the short name when the address gives none.
            placeName?.ifEmpty { null }?.let { PlaceLabel.city(it) ?: PlaceLabel.short(it) } ?: name,
            Modifier.align(Alignment.BottomStart).padding(horizontal = if (isWide) 17.dp else 14.dp, vertical = 13.dp),
            style = (if (isWide) Vinarium.type.title3 else Vinarium.type.headline).copy(letterSpacing = (-0.5).sp), color = colors.label, maxLines = 2, overflow = TextOverflow.Ellipsis,
        )
    }
}

val TastingPlace.coordinates: String get() = "%.4f, %.4f".format(latitude, longitude)

/** Fields, two roads and a stream, turned by the place's own coordinates so two places do not look alike; no claim of being a map. */
@Composable
fun PlaceGround(place: TastingPlace, modifier: Modifier = Modifier, pin: Offset = Offset(0.5f, 0.5f)) {
    val isDark = Vinarium.colors.isDark
    val ground = if (isDark) Color(0xFF2A3A2A) else Color(0xFFD5EBB0)
    val field = if (isDark) Color(0xFF314731) else Color(0xFFC3E49B)
    val road = if (isDark) Color(0xFF55605A) else Color(0xFFFBFDF6)
    val water = if (isDark) Color(0xFF2F5870) else Color(0xFF9ED7F0)
    val angle = remember(place) { ((place.latitude + place.longitude) * 137).mod(50.0).toFloat() - 25 }
    val glyph = rememberVectorPainter(Symbol("place.fill"))
    Canvas(modifier.clipToBounds()) {
        drawRect(ground)
        val unit = maxOf(size.width, size.height)
        rotate(angle) {
            drawRect(field, Offset(size.width * 0.62f, -unit), Size(unit, unit * 1.35f))
            drawRect(field, Offset(-unit, size.height * 0.7f), Size(unit * 1.25f, unit))
        }
        fun curve(color: Color, width: Dp, from: Offset, bend: Offset, to: Offset) = drawPath(
            Path().apply {
                moveTo(from.x * size.width, from.y * size.height)
                quadraticTo(bend.x * size.width, bend.y * size.height, to.x * size.width, to.y * size.height)
            },
            color, style = Stroke(width.toPx(), cap = StrokeCap.Round),
        )
        val lean = angle / 100
        curve(water, 2.5.dp, Offset(0.55f, 1.1f), Offset(0.8f, 0.6f + lean), Offset(1.1f, 0.35f))
        curve(road, 5.dp, Offset(-0.1f, 0.3f + lean), Offset(0.4f, 0.75f), Offset(1.1f, 0.62f - lean))
        curve(road, 3.dp, Offset(0.3f - lean, -0.1f), Offset(0.42f, 0.5f), Offset(0.24f + lean, 1.1f))
        // The words stand on its foot.
        drawRect(Brush.verticalGradient(0.45f to ground.copy(alpha = 0f), 0.95f to ground.copy(alpha = 0.92f)))
        val center = Offset(pin.x * size.width, pin.y * size.height)
        val radius = 14.dp.toPx()
        val rim = radius + 2.dp.toPx()
        drawPath(
            Path().apply {
                moveTo(center.x - rim * 0.45f, center.y + rim * 0.8f)
                lineTo(center.x, center.y + rim + 5.dp.toPx())
                lineTo(center.x + rim * 0.45f, center.y + rim * 0.8f)
                close()
            },
            Color.White,
        )
        drawCircle(Color.White, rim, center)
        drawCircle(Color(0xFFFF383C), radius, center)
        val side = 16.dp.toPx()
        translate(center.x - side / 2, center.y - side / 2) { with(glyph) { draw(Size(side, side), colorFilter = ColorFilter.tint(Color.White)) } }
    }
}

@Preview(showBackground = true)
@Composable
private fun PlaceTilePreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        PlaceTile("Margaux, France", TastingPlace(45.0436, -0.6731), Modifier.weight(1f)) {}
        PlaceTile("Chez Paul", null, Modifier.weight(1f)) {}
    }
}
