package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.KnownPeople
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.components.organisms.CompanionAvatars
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/** Faces to tap instead of typing a name. Whoever is chosen carries a check, and a second tap takes them away. */
@Composable
fun PersonShortcuts(people: List<TastingCompanion>, chosen: List<String>, modifier: Modifier = Modifier, onTap: (TastingCompanion) -> Unit) {
    LazyRow(modifier, contentPadding = PaddingValues(horizontal = 5.dp)) {
        items(people, key = { it.name }) { person ->
            val isChosen = person.name in chosen
            Column(
                Modifier.animateItem().width(80.dp).selectable(isChosen, null, null, role = Role.Checkbox) { onTap(person) }.semantics(mergeDescendants = true) { contentDescription = person.name },
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Face(person, isChosen)
                Spacer(Modifier.height(6.dp))
                // The first name leads, the rest goes under it: "Jean-Claude" over "Mottet".
                val words = person.name.trim().split(Regex("\\s+"), 2)
                Text(words.first(), style = Vinarium.type.caption.copy(fontWeight = if (isChosen) FontWeight.SemiBold else null), color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(words.getOrElse(1) { " " }, style = Vinarium.type.caption, color = Vinarium.colors.secondaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

@Composable
private fun Face(person: TastingCompanion, isChosen: Boolean) {
    val check by animateFloatAsState(if (isChosen) 1f else 0f, Motion.spring(0.2, 0.15), label = "check")
    Box {
        // The gap is cut out of the portrait: the card under it can be any colour.
        Box(
            Modifier.graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
                drawContent()
                if (check > 0) drawCircle(Color.Black, 13.dp.toPx() * check, Offset(size.width - 6.5.dp.toPx(), size.height - 7.5.dp.toPx()), blendMode = BlendMode.Clear)
            },
        ) { CompanionAvatars(listOf(person), 50.dp, Color.Transparent) }
        Box(
            Modifier.align(Alignment.BottomEnd).offset(4.dp, 3.dp).graphicsLayer {
                scaleX = check
                scaleY = check
            }.size(21.dp).background(Vinarium.colors.blue, CircleShape),
            contentAlignment = Alignment.Center,
        ) { Icon(Symbol("checkmark"), null, Modifier.size(15.dp), tint = Color.White) }
    }
}

/** Someone the bottle was tasted with, and the button that takes them away. */
@Composable
fun CompanionRow(person: TastingCompanion, divider: Boolean = false, onRemove: () -> Unit) = FormRow(divider = divider) {
    CompanionAvatars(listOf(person), 34.dp, Color.Transparent)
    Text(person.name, Modifier.weight(1f), style = Vinarium.type.body, color = Vinarium.colors.label)
    val label = "${L("Supprimer")}, ${person.name}"
    Icon(Symbol("xmark.circle.fill"), label, Modifier.size(24.dp).plainClickable(onClick = onRemove), tint = Vinarium.colors.secondaryLabel)
}

@Preview(showBackground = true)
@Composable
private fun PersonShortcutsPreview() = PreviewSurface {
    Column {
        PersonShortcuts(KnownPeople.previews.map { it.companion }, listOf("Sophie Bernard"), Modifier.padding(vertical = 16.dp)) {}
        CompanionRow(TastingCompanion("Camille Roy")) {}
    }
}
