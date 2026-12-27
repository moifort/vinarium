package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.features.wines.components.molecules.PlaceGround
import com.polyforms.vinarium.features.wines.components.molecules.coordinates
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.TextLink
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.SheetBar
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** A place found for what was typed. */
data class PlaceSuggestion(val title: String, val subtitle: String, val place: TastingPlace)

/** Finds where a bottle was tasted: type, tap a place, or say there is none. */
@Composable
fun LocationEditorSheet(
    /** Looks a place up; empty when nothing matches or the phone is offline. */
    search: suspend (String) -> List<PlaceSuggestion>,
    onClose: () -> Unit,
    onConfirm: suspend (TastingPlace?) -> Unit,
) {
    val colors = Vinarium.colors
    val scope = rememberCoroutineScope()
    val focus = remember { FocusRequester() }
    var query by remember { mutableStateOf("") }
    var suggestions by remember { mutableStateOf<List<PlaceSuggestion>>(emptyList()) }
    var saving by remember { mutableStateOf<TastingPlace?>(null) }
    var isClearing by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { focus.requestFocus() }
    LaunchedEffect(query) {
        if (query.isBlank()) {
            suggestions = emptyList()
            return@LaunchedEffect
        }
        // A pause in the typing: one request a word, not one a letter.
        delay(300)
        suggestions = search(query.trim())
    }
    val isBusy = isClearing || saving != null
    fun confirm(place: TastingPlace?) {
        saving = place
        isClearing = place == null
        scope.launch {
            onConfirm(place)
            saving = null
            isClearing = false
        }
    }
    Column(Modifier.fillMaxWidth().fillMaxHeight(0.95f).imePadding()) {
        SheetBar(L("Ajuster le lieu"), leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose) }) {
            TextLink(L("Rétablir"), color = colors.red, enabled = query.isNotEmpty()) { query = "" }
        }
        PlainTextField(query, { query = it }, L("Rechercher"), Modifier.padding(horizontal = 16.dp, vertical = 12.dp).fillMaxWidth(), focusRequester = focus, imeAction = ImeAction.Search, onDone = {}) { field ->
            Row(Modifier.background(colors.tertiaryFill, RoundedCornerShape(12.dp)).padding(horizontal = 12.dp, vertical = 10.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
                Icon(Symbol("magnifyingglass"), null, Modifier.size(21.dp), tint = colors.secondaryLabel)
                Box(Modifier.weight(1f)) { field() }
                if (query.isNotEmpty()) Icon(Symbol("xmark.circle.fill"), L("Effacer la recherche"), Modifier.size(21.dp).plainClickable { query = "" }, tint = colors.secondaryLabel)
            }
        }
        LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(bottom = 24.dp)) {
            item { PlaceRow(L("Aucun lieu"), "", "mappin.slash", colors.red, isClearing, !isBusy) { confirm(null) } }
            if (suggestions.isNotEmpty()) item {
                Text(L("Lieux sur le plan"), Modifier.padding(start = 20.dp, top = 18.dp, bottom = 6.dp).semantics { heading() }, style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.secondaryLabel)
            }
            items(suggestions) { found -> PlaceRow(found.title, found.subtitle, "place.fill", colors.blue, saving == found.place, !isBusy) { confirm(found.place) } }
        }
    }
}

@Composable
private fun PlaceRow(title: String, subtitle: String, symbol: String, badge: Color, isWorking: Boolean, enabled: Boolean, onClick: () -> Unit) {
    val colors = Vinarium.colors
    Row(Modifier.fillMaxWidth().clickable(enabled, role = Role.Button, onClick = onClick).heightIn(min = 52.dp).padding(horizontal = 20.dp, vertical = 8.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Box(Modifier.size(28.dp).background(badge, CircleShape), contentAlignment = Alignment.Center) { Icon(Symbol(symbol), null, Modifier.size(17.dp), tint = Color.White) }
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(title, style = if (subtitle.isEmpty()) Vinarium.type.body else Vinarium.type.subheadline, color = colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (subtitle.isNotEmpty()) Text(subtitle, style = Vinarium.type.caption, color = colors.secondaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (isWorking) CircularProgressIndicator(Modifier.size(18.dp), color = colors.secondaryLabel, strokeWidth = 2.dp)
    }
    VinariumDivider(Modifier.padding(start = 60.dp))
}

/** The tasting place: its name over its pin, the phone's own map one tap away, "Ajuster" to change it. */
@Composable
fun LocationMapSheet(place: TastingPlace, canAdjust: Boolean, onClose: () -> Unit, onOpenMap: () -> Unit, onAdjust: () -> Unit) {
    Column(Modifier.fillMaxWidth()) {
        SheetBar(L("Lieu de dégustation"), place.name?.ifEmpty { null } ?: place.coordinates, leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose) }) {
            if (canAdjust) TextLink(L("Ajuster"), onClick = onAdjust)
        }
        PlaceGround(place, Modifier.fillMaxWidth().height(320.dp))
        Column(Modifier.navigationBarsPadding().padding(20.dp)) { ProminentButton(L("Ouvrir la carte"), onClick = onOpenMap) }
    }
}

@Preview
@Composable
private fun LocationMapSheetPreview() = PreviewSurface { LocationMapSheet(TastingPlace(45.0436, -0.6731, "Margaux, France"), true, {}, {}, {}) }
