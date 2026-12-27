package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.KnownPeople
import com.polyforms.vinarium.features.wines.LocalKnownPeople
import com.polyforms.vinarium.features.wines.PersonRole
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.Thumbnail
import com.polyforms.vinarium.features.wines.components.molecules.CompanionRow
import com.polyforms.vinarium.features.wines.components.molecules.PersonShortcuts
import com.polyforms.vinarium.features.wines.names
import com.polyforms.vinarium.features.wines.narrowed
import com.polyforms.vinarium.features.wines.selecting
import com.polyforms.vinarium.features.wines.suggested
import com.polyforms.vinarium.features.wines.toggling
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.rememberContactPicker

/**
 * The form row that asks for a person: its field, and under it the people already named on a bottle,
 * whoever is likeliest for this part first. Typing narrows them. With nobody known yet, the row is its
 * field alone.
 */
@Composable
fun PersonRow(
    role: PersonRole,
    chosen: List<String>,
    onTap: (TastingCompanion) -> Unit,
    /** What the field holds. It narrows nothing when it is the name it settled on: the others stay one tap away. */
    typed: String = "",
    settled: String = "",
    divider: Boolean = true,
    field: @Composable RowScope.() -> Unit,
) {
    val known = LocalKnownPeople.current
    val people = known?.people.orEmpty()
    // Settled when the row opens, so nobody moves under the finger; newcomers join at the end.
    var order by remember { mutableStateOf(people.suggested(role, chosen)) }
    LaunchedEffect(known) { known?.refresh() }
    LaunchedEffect(people.map { it.name }) {
        val new = people.suggested(role, chosen).filter { it !in order }
        order = new.filter { it in chosen } + order + new.filter { it !in chosen }
    }
    val byName = people.associateBy { it.name }
    val shown = order.narrowed(if (typed == settled) "" else typed).mapNotNull { byName[it]?.companion }
    Column {
        FormRow(divider = false, content = field)
        if (shown.isNotEmpty()) PersonShortcuts(shown, chosen, Modifier.padding(bottom = 10.dp), onTap)
        if (divider) VinariumDivider(Modifier.padding(start = 16.dp))
    }
}

/** One person asked by a form: typed, taken from the contacts, or tapped among those already named on a bottle. */
@Composable
fun PersonField(
    role: PersonRole,
    name: String,
    onName: (String) -> Unit,
    /** The name the field opened with. */
    initial: String = "",
    divider: Boolean = true,
    /** The person picked, portrait included; null once they are taken away. */
    onPick: (TastingCompanion?) -> Unit = {},
    title: @Composable () -> Unit,
) {
    // The last name that was picked rather than typed.
    var picked by remember { mutableStateOf<String?>(null) }
    fun pick(person: TastingCompanion?) {
        onName(person?.name.orEmpty())
        picked = person?.name.orEmpty()
        onPick(person)
    }
    val typed = name.trim()
    PersonRow(role, listOf(typed), { pick(if (it.name == typed) null else it) }, typed, picked ?: initial, divider) {
        title()
        PlainTextField(name, onName, L("Nom"), Modifier.weight(1f), capitalization = KeyboardCapitalization.Words, textAlign = TextAlign.End)
        ContactsButton(Vinarium.colors.blue) { pick(it) }
    }
}

/** Opens the contacts of the phone, beside a field that asks for a name. */
@Composable
fun ContactsButton(tint: Color = Vinarium.colors.label, onPick: (TastingCompanion) -> Unit) {
    val open = rememberContactPicker { onPick(TastingCompanion(it.name, it.portrait?.let(Thumbnail::of))) }
    Icon(Symbol("person.crop.circle"), L("Contacts"), Modifier.size(28.dp).plainClickable(onClick = open), tint = tint)
}

/** "Avec", the button that opens the contacts, the faces to tap, then whoever is already there. */
@Composable
fun CompanionsRows(contacts: List<TastingCompanion>, divider: Boolean = false, ink: Color = Vinarium.colors.secondaryLabel, onChange: (List<TastingCompanion>) -> Unit) {
    val known = LocalKnownPeople.current
    val current by rememberUpdatedState(contacts)
    val open = rememberContactPicker { picked ->
        val person = TastingCompanion(picked.name, picked.portrait?.let(Thumbnail::of))
        onChange(current.selecting(known?.completed(person) ?: person))
    }
    PersonRow(PersonRole.COMPANION, contacts.names, { onChange(contacts.toggling(it)) }, divider = divider || contacts.isNotEmpty()) {
        FormLabel(L("Avec"), "person.2", Modifier.weight(1f), ink)
        Row(Modifier.plainClickable(onClick = open), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Icon(Symbol("plus.circle"), null, Modifier.size(22.dp), tint = Vinarium.colors.accent)
            Text(L("Ajouter"), style = Vinarium.type.body, color = Vinarium.colors.accent)
        }
    }
    contacts.forEachIndexed { index, person ->
        key(person.name) { CompanionRow(person, divider || index < contacts.lastIndex) { onChange(contacts.filter { it.name != person.name }) } }
    }
}

/** A `Label` of a form: its symbol and its words. */
@Composable
fun FormLabel(title: String, symbol: String, modifier: Modifier = Modifier, ink: Color = Vinarium.colors.secondaryLabel, tint: Color = ink) {
    Row(modifier, Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Icon(Symbol(symbol), null, Modifier.size(22.dp), tint = tint)
        Text(title, style = Vinarium.type.body, color = ink)
    }
}

/** Its label over a field several lines tall. */
@Composable
fun NotesRow(label: String, value: String, placeholder: String, divider: Boolean = false, minLines: Int = 3, maxLines: Int = 6, onChange: (String) -> Unit) = FormRow(divider = divider) {
    Column(Modifier.padding(vertical = 4.dp), Arrangement.spacedBy(8.dp)) {
        FormLabel(label, "text.quote")
        PlainTextField(value, onChange, placeholder, Modifier.fillMaxWidth(), singleLine = false, minLines = minLines, maxLines = maxLines)
    }
}

@Preview(showBackground = true)
@Composable
private fun PersonRowPreview() = PreviewSurface {
    CompositionLocalProvider(LocalKnownPeople provides KnownPeople.preview()) {
        FormSection(modifier = Modifier.padding(vertical = 16.dp)) {
            CompanionsRows(listOf(TastingCompanion("Camille Roy")), divider = true) {}
            PersonField(PersonRole.GIVER, "", {}, divider = false) { FormLabel(L("Offert par"), "gift") }
        }
    }
}
