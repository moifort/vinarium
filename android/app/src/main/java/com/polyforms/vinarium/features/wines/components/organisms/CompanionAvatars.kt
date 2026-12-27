package com.polyforms.vinarium.features.wines.components.organisms

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The faces of a group, at most three and a count; the words beside them name the group for TalkBack. */
@Composable
fun CompanionAvatars(
    people: List<TastingCompanion>,
    size: Dp,
    border: Color,
    modifier: Modifier = Modifier,
    overflowInk: Color = Vinarium.colors.secondaryLabel,
    overflowFill: Color = Vinarium.colors.secondaryBackground,
) {
    val text = TextStyle(fontSize = (size.value * 0.37f).sp, lineHeight = (size.value * 0.45f).sp, fontWeight = FontWeight.SemiBold)
    Row(modifier.clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy(-size / 4)) {
        for (person in people.take(3)) Rimmed(size, border) {
            val photo = remember(person.thumbnail) {
                person.thumbnail?.bytes?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }?.asImageBitmap()
            }
            if (photo != null) {
                Image(photo, null, Modifier.size(size), contentScale = ContentScale.Crop)
            } else {
                Box(Modifier.size(size).background(Brush.linearGradient(listOf(Color(0xFFB97182), Color(0xFF842A50)))), contentAlignment = Alignment.Center) {
                    Text(person.initials, style = text, color = Color.White, maxLines = 1)
                }
            }
        }
        if (people.size > 3) Rimmed(size, border) {
            Box(Modifier.size(size).background(overflowFill), contentAlignment = Alignment.Center) { Text("+${people.size - 3}", style = text, color = overflowInk, maxLines = 1) }
        }
    }
}

@Composable
private fun Rimmed(size: Dp, border: Color, content: @Composable () -> Unit) {
    val rim = 1.75.dp
    Box(Modifier.size(size).drawBehind { if (border.alpha > 0) drawCircle(border, this.size.minDimension / 2 + rim.toPx()) }.clip(CircleShape)) { content() }
}

@Preview(showBackground = true)
@Composable
private fun CompanionAvatarsPreview() = PreviewSurface {
    CompanionAvatars(listOf("Camille Roy", "Paul", "Marie D", "Léa", "Hugo").map { TastingCompanion(it) }, 40.dp, Color.White, Modifier.padding(16.dp))
}
