package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveCard
import com.polyforms.vinarium.features.cellar.CaveRails
import com.polyforms.vinarium.features.cellar.CaveSearch
import com.polyforms.vinarium.features.cellar.CaveSearchTag
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.DrinkKind
import com.polyforms.vinarium.features.cellar.MomentKind
import com.polyforms.vinarium.features.cellar.components.molecules.CaveSearchTagLabel
import com.polyforms.vinarium.features.cellar.components.molecules.fill
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry

/** Stands before the text while the field holds tags: erasing it is a press on delete with nothing left to erase. */
private const val GUARD = "\u200B"

/**
 * The cave's search field, holding tags before its text, and the tags it offers under it while it is
 * being used (`CaveSearchBar.swift`).
 */
@Composable
fun CaveSearchBar(
    prompt: String,
    search: CaveSearch,
    isFocused: Boolean,
    onFocus: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    offer: CaveSearch.Offer = CaveSearch.Offer(),
    /** How many rows the cellars shown have, for a slot typed by its name. */
    rows: Int = 0,
    onChange: (CaveSearch) -> Unit,
) {
    Column(modifier, Arrangement.spacedBy(5.dp)) {
        Field(prompt, search, offer, rows, isFocused, onFocus, onChange)
        AnimatedVisibility(isFocused && offer.lines.isNotEmpty(), enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            Column {
                for (line in offer.lines) LazyRow(contentPadding = PaddingValues(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    items(line, key = { it.name }) { tag ->
                        Box(Modifier.animateItem().sizeIn(minWidth = 32.dp, minHeight = 44.dp).plainClickable { onChange(search.adding(tag)) }, contentAlignment = Alignment.Center) { CaveSearchTagLabel(tag) }
                    }
                }
            }
        }
    }
}

@Composable
private fun Field(prompt: String, search: CaveSearch, offer: CaveSearch.Offer, rows: Int, isFocused: Boolean, onFocus: (Boolean) -> Unit, onChange: (CaveSearch) -> Unit) {
    val colors = Vinarium.colors
    val focus = LocalFocusManager.current
    val scroll = rememberScrollState()
    /** The last tag, picked by a first press on delete. */
    var selected by remember(search) { mutableStateOf<CaveSearchTag?>(null) }
    var hadFocus by remember { mutableStateOf(false) }
    val guard = if (search.tags.isEmpty()) "" else GUARD
    val written = guard + search.text
    var field by remember { mutableStateOf(TextFieldValue(written, TextRange(written.length))) }
    if (field.text != written) field = TextFieldValue(written, TextRange(written.length))
    // Being typed, the text stays in sight; read back, the first tags do.
    LaunchedEffect(search.tags.size, isFocused) { if (isFocused) scroll.animateScrollTo(scroll.maxValue) else scroll.animateScrollTo(0) }

    fun edit(value: TextFieldValue) {
        val last = search.tags.lastOrNull()
        if (last != null && !value.text.startsWith(GUARD)) {
            // Kept in place, so the next press erases it again.
            field = TextFieldValue(written, TextRange(minOf(written.length, 1)))
            if (search.text.isNotEmpty() && value.text.isEmpty()) onChange(search.copy(text = "")) else if (selected == last) onChange(search.removing(last)) else selected = last
            return
        }
        field = value.copy(selection = TextRange(maxOf(value.selection.start, guard.length), maxOf(value.selection.end, guard.length)))
        val text = value.text.removePrefix(guard)
        if (text == search.text) return
        val typed = search.copy(text = text)
        // A space ends a slot's name, which becomes its tag.
        onChange((if (text.lastOrNull()?.isWhitespace() == true) typed.placed(rows) else null) ?: typed)
    }

    Row(
        Modifier.padding(horizontal = 20.dp).fillMaxWidth().heightIn(min = 44.dp).background(colors.secondaryFill, CircleShape).padding(horizontal = 13.dp),
        Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
    ) {
        Icon(Symbol("magnifyingglass"), null, Modifier.size(22.dp), tint = colors.secondaryLabel)
        BoxWithConstraints(Modifier.weight(1f)) {
            val whole = maxWidth
            Row(Modifier.horizontalScroll(scroll), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
                for (tag in search.tags) key(tag) { TagMenu(tag, offer.alternatives[tag].orEmpty(), selected == tag, { onChange(search.replacing(tag, it)) }) { onChange(search.removing(tag)) } }
                BasicTextField(
                    field, ::edit,
                    // Past what is written in it, the line scrolls.
                    (if (search.tags.isEmpty()) Modifier.width(whole) else Modifier.widthIn(min = 72.dp).width(IntrinsicSize.Max)).heightIn(min = 44.dp).onFocusChanged {
                        // Told once as it is placed, before anyone touched it.
                        if (it.isFocused != hadFocus) onFocus(it.isFocused)
                        hadFocus = it.isFocused
                    }.semantics { contentDescription = prompt },
                    textStyle = Vinarium.type.body.copy(color = colors.label), cursorBrush = SolidColor(colors.accent), singleLine = true,
                    keyboardOptions = KeyboardOptions(KeyboardCapitalization.None, autoCorrectEnabled = false, imeAction = ImeAction.Search),
                    keyboardActions = KeyboardActions { search.placed(rows)?.let(onChange) ?: focus.clearFocus() },
                    decorationBox = { inner ->
                        Box(contentAlignment = Alignment.CenterStart) {
                            if (search.tags.isEmpty() && search.text.isEmpty()) Text(prompt, style = Vinarium.type.body, color = colors.tertiaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            inner()
                        }
                    },
                )
            }
        }
        if (search.isActive) IconButton({
            onChange(CaveSearch())
            focus.clearFocus()
        }, Modifier.size(44.dp).offset(x = 12.dp)) { Icon(Symbol("xmark.circle.fill"), L("Effacer"), Modifier.size(20.dp), tint = colors.secondaryLabel) }
    }
}

/** The tag's own menu: what it can be changed for, and to take it out. */
@Composable
private fun TagMenu(tag: CaveSearchTag, alternatives: List<CaveSearchTag>, isSelected: Boolean, onReplace: (CaveSearchTag) -> Unit, onRemove: () -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Box(Modifier.heightIn(min = 44.dp).plainClickable { isOpen = true }, contentAlignment = Alignment.Center) {
        CaveSearchTagLabel(tag, isSelected = isSelected)
        val entries = alternatives.map { other ->
            MenuEntry.Item(
                other.name, when (other) { is CaveSearchTag.Drink -> "circle.fill"; is CaveSearchTag.Moment -> other.kind.symbol; is CaveSearchTag.Place -> null },
                checked = other == tag, tint = (other as? CaveSearchTag.Drink)?.kind?.fill,
            ) { onReplace(other) }
        }
        MenuEntries(entries + MenuEntry.Divider + MenuEntry.Item(L("Retirer"), "trash", destructive = true, action = onRemove), isOpen) { isOpen = false }
    }
}

@Preview(showBackground = true)
@Composable
private fun CaveSearchBarPreview() = PreviewSurface {
    val search = CaveSearch(listOf(CaveSearchTag.Drink(DrinkKind.RED), CaveSearchTag.Moment(MomentKind.READY)))
    val rails = CaveRails.of(CellarFixtures.wines.map(CaveCard::of), CellarFixtures.cellars, "bas", freeOnly = false, knowsFreeSlots = true, search)
    Column(Modifier.padding(vertical = 16.dp), Arrangement.spacedBy(16.dp)) {
        CaveSearchBar("Vin, domaine, cave", CaveSearch(), false, {}) {}
        CaveSearchBar("Vin, domaine, cave", search, true, {}, offer = rails.offer) {}
    }
}
