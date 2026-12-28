package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.components.organisms.CompanionAvatars
import com.polyforms.vinarium.features.wines.firstNames
import com.polyforms.vinarium.features.wines.names
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.compact
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.organisms.ellipticalGradient
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/** What surrounds a bottle: who gave it, who recommended it, who shared it, where it was tasted, or a file to join. */
enum class ActionTileKind(private val key: String, val symbol: String, private val light: Inks, private val dark: Inks) {
    GIVER("Offert par", "gift", Inks(0xFF681C39, 0xFFA1224D, 0xFFFFD3DF, 0xFFFFF0F4), Inks(0xFFFFD7E0, 0xFFED829E, 0xFF542432, 0xFF1D161A, 0xFF562735)),
    RECOMMENDATION("Conseillé par", "person.badge.plus", Inks(0xFF713509, 0xFF92450A, 0xFFFFE0AE, 0xFFFFF6E7), Inks(0xFFFFDFAE, 0xFFFFB75A, 0xFF573718, 0xFF201B16, 0xFF523C23)),
    COMPANY("Dégusté avec", "person.2", Inks(0xFF155346, 0xFF086A56, 0xFFBFEADE, 0xFFEDF9F5), Inks(0xFFBCF1E3, 0xFF76DFC5, 0xFF184D42, 0xFF142320, 0xFF265347)),
    PLACE("Lieu", "place.fill", Inks(0xFF123F6B, 0xFF1762A8, 0xFFC6E0FB, 0xFFEFF6FE), Inks(0xFFCFE6FF, 0xFF7FBCF5, 0xFF1D4166, 0xFF151F29, 0xFF2A4A68)),
    ATTACHMENT("Pièce jointe", "paperclip", Inks(0xFF432773, 0xFF6B3EB0, 0xFFE3D6FF, 0xFFF6F1FF), Inks(0xFFE3D3FF, 0xFFC7A6FD, 0xFF413063, 0xFF201A2A, 0xFF45365A));

    val label: String get() = L(key)
    internal val inks: Inks @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) dark else light

    internal class Inks(val ink: Color, val icon: Color, val start: Color, val end: Color, val edge: Color?) {
        constructor(ink: Long, icon: Long, start: Long, end: Long, edge: Long? = null) : this(Color(ink), Color(icon), Color(start), Color(end), edge?.let(::Color))
    }
}

/** One tile of what surrounds a bottle. Empty, it shows its symbol and a plus; filled, the people's portraits and names. */
@Composable
fun WineActionTile(
    kind: ActionTileKind,
    modifier: Modifier = Modifier,
    people: List<TastingCompanion> = emptyList(),
    /** Three to a row. */
    compact: Boolean = false,
    isWorking: Boolean = false,
    /** Something was written without naming anyone: a recommendation's words alone. */
    isFilled: Boolean = false,
    enabled: Boolean = true,
    onClick: () -> Unit,
) {
    val inks = kind.inks
    val shape = RoundedCornerShape(17.dp)
    Box(
        modifier.clip(shape)
            .drawBehind { ellipticalGradient(listOf(0f to inks.start, 1f to inks.end), Offset.Zero, size.width * 0.9f, size.height * 0.9f) }
            .then(if (inks.edge != null) Modifier.border(1.dp, inks.edge, shape) else Modifier)
            .plainClickable(enabled, onClick = onClick),
        Alignment.CenterStart,
    ) { if (people.isEmpty()) Shortcut(kind, inks, isWorking, isFilled) else People(kind, inks, people, compact) }
}

private val words = TextStyle(fontSize = 15.sp, lineHeight = 20.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.4).sp)

@Composable
private fun People(kind: ActionTileKind, inks: ActionTileKind.Inks, people: List<TastingCompanion>, compact: Boolean) {
    Column(Modifier.defaultMinSize(minHeight = 94.dp).fillMaxWidth().padding(horizontal = if (compact) 9.dp else 13.dp, vertical = 11.dp), Arrangement.spacedBy(8.dp)) {
        CompanionAvatars(people, if (!compact) 36.dp else if (people.size > 2) 26.dp else 33.dp, inks.end, overflowInk = inks.end, overflowFill = inks.ink)
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            FittedText(kind.label, words.copy(color = inks.ink), least = 0.74f)
            val said = people.names.joinToString(", ")
            Text(
                if (people.size <= 2) people.firstNames else L("%lld personnes", people.size), Modifier.semantics { contentDescription = said },
                style = Vinarium.type.footnote, color = inks.ink.copy(alpha = 0.85f), maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun Shortcut(kind: ActionTileKind, inks: ActionTileKind.Inks, isWorking: Boolean, isFilled: Boolean) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 9.dp, vertical = 12.dp), Arrangement.spacedBy(15.dp)) {
        Row(verticalAlignment = Alignment.Top) {
            Icon(Symbol(kind.symbol), null, Modifier.size(25.dp), tint = inks.icon)
            Spacer(Modifier.weight(1f))
            if (isWorking) CircularProgressIndicator(Modifier.size(18.dp), color = inks.ink, strokeWidth = 2.dp)
            else Box(Modifier.size(19.dp).background(inks.ink.copy(alpha = 0.09f), CircleShape), contentAlignment = Alignment.Center) {
                Icon(Symbol(if (isFilled) "checkmark" else "plus"), null, Modifier.size(14.dp), tint = inks.ink)
            }
        }
        FittedText(kind.label, words.copy(color = inks.ink), least = 0.74f)
    }
}

@Preview(showBackground = true)
@Composable
private fun WineActionTilePreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        WineActionTile(ActionTileKind.GIVER, Modifier.weight(1f), listOf(TastingCompanion("Julien"))) {}
        WineActionTile(ActionTileKind.PLACE, Modifier.weight(1f)) {}
        WineActionTile(ActionTileKind.ATTACHMENT, Modifier.weight(1f), isWorking = true) {}
    }
}
