package com.polyforms.vinarium.features.dashboard.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.dashboard.DashboardFixtures
import com.polyforms.vinarium.features.dashboard.DashboardWine
import com.polyforms.vinarium.features.dashboard.home
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.WorkingRing
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork
import com.polyforms.vinarium.shared.components.organisms.labelText
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * Asks before the carousel's heart adds a wine to the favourites or takes it off: the action as the
 * title, the bottle beside what it is, and one button that repeats the action
 * (`FavoriteConfirmationSheet.swift`). Nothing about a tasting is asked.
 */
@Composable
fun FavoriteConfirmationSheet(wine: DashboardWine, isSaving: Boolean, onClose: () -> Unit, onConfirm: () -> Unit) {
    val action = if (wine.isFavorite) L("Retirer des favoris") else L("Ajouter aux favoris")
    val colors = Vinarium.colors
    Column(Modifier.padding(horizontal = 24.dp).padding(top = 20.dp, bottom = 12.dp).navigationBarsPadding()) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(action, Modifier.weight(1f).semantics { heading() }, fontSize = 21.sp, lineHeight = 25.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.7).sp, color = colors.label)
            Box(Modifier.size(36.dp).clip(CircleShape).background(colors.tertiaryFill).clickable(role = Role.Button, onClick = onClose), Alignment.Center) {
                Icon(Symbol("xmark"), L("Fermer"), Modifier.size(19.dp), tint = colors.secondaryLabel)
            }
        }
        Row(Modifier.padding(top = 14.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
            BottleArtwork(remember(wine) { wine.style }, remember(wine) { wine.labelText }, 150.dp)
            Column(Modifier.weight(1f).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(6.dp)) {
                Text(listOfNotNull(wine.name, wine.vintage).joinToString(" · "), style = Vinarium.type.headline, color = colors.label)
                wine.appellation?.let { Text(it, style = Vinarium.type.subheadline, color = colors.secondaryLabel) }
                Text(kindLine(wine), style = Vinarium.type.subheadline, color = colors.secondaryLabel)
            }
        }
        Box(
            Modifier.padding(top = 18.dp).fillMaxWidth().height(49.dp).clip(CircleShape).background(Color(0xFF8B2442)).clickable(!isSaving, role = Role.Button, onClick = onConfirm),
            Alignment.Center,
        ) {
            if (isSaving) CompositionLocalProvider(LocalContentColor provides Color.White) { WorkingRing() }
            else Text(action, fontSize = 16.sp, lineHeight = 21.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
        }
    }
}

/** "Rouge · B4", the cellar's name before the slot once there are several. */
private fun kindLine(wine: DashboardWine): String {
    val place = if (!wine.hasSlot) wine.cellarDisplayName else listOfNotNull(wine.cellarDisplayName.takeIf { wine.hasMultipleCellars }, wine.position).joinToString(" ")
    return listOfNotNull(wine.kindText, place).joinToString(" · ")
}

@Preview(showBackground = true)
@Composable
private fun FavoriteConfirmationSheetPreview() = PreviewSurface { FavoriteConfirmationSheet(DashboardFixtures.home.featured[2], false, {}) {} }
