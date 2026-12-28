package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.GiftDraft
import com.polyforms.vinarium.features.wines.KnownPeople
import com.polyforms.vinarium.features.wines.LocalKnownPeople
import com.polyforms.vinarium.features.wines.PeopleTarget
import com.polyforms.vinarium.features.wines.PersonRole
import com.polyforms.vinarium.features.wines.RecommendationDraft
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.TastingDraft
import com.polyforms.vinarium.features.wines.components.molecules.CompanionRow
import com.polyforms.vinarium.features.wines.matchesName
import com.polyforms.vinarium.features.wines.names
import com.polyforms.vinarium.features.wines.selecting
import com.polyforms.vinarium.features.wines.toggling
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ConfirmButton
import com.polyforms.vinarium.shared.components.atoms.InteractiveStarRating
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.DateField
import com.polyforms.vinarium.shared.platform.SheetBar
import java.time.Instant

/** The frame of the wine page's short forms: a bar with its cross and its check, then the sections. */
@Composable
internal fun FormSheet(title: String, onClose: () -> Unit, enabled: Boolean = true, onConfirm: suspend () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().imePadding()) {
        SheetBar(title, leading = { ToolbarIconButton(L("Annuler"), "xmark", onClick = onClose) }) { ConfirmButton(L("Confirmer"), enabled, action = onConfirm) }
        Column(Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState()).navigationBarsPadding().padding(top = 4.dp, bottom = 24.dp), Arrangement.spacedBy(24.dp), content = content)
    }
}

/** A bottle drunk: with whom, how good, when, and what was thought of it. */
@Composable
fun ConsumptionSheet(contacts: List<TastingCompanion>, onClose: () -> Unit, onConfirm: suspend (TastingDraft) -> Boolean) {
    var draft by remember { mutableStateOf(TastingDraft(consumedDate = Instant.now(), contacts = contacts)) }
    val known = LocalKnownPeople.current
    FormSheet(L("Consommation"), onClose, onConfirm = {
        if (onConfirm(draft)) known?.remember(draft.contacts.filter { it !in contacts }, PersonRole.COMPANION)
    }) {
        FormSection { CompanionsRows(draft.contacts) { draft = draft.copy(contacts = it) } }
        FormSection {
            FormRow { InteractiveStarRating(draft.rating) { draft = draft.copy(rating = it) } }
            FormRow {
                FormLabel(L("Date"), "calendar", Modifier.weight(1f))
                DateField(draft.consumedDate ?: Instant.now()) { draft = draft.copy(consumedDate = it) }
            }
            NotesRow(L("Commentaires"), draft.tastingNotes, L("Vos impressions, arômes, accords...")) { draft = draft.copy(tastingNotes = it) }
        }
    }
}

/** A bottle given away: when, and to whom. */
@Composable
fun GiftSheet(onClose: () -> Unit, onConfirm: suspend (GiftDraft) -> Boolean) {
    var draft by remember { mutableStateOf(GiftDraft()) }
    var recipient by remember { mutableStateOf<TastingCompanion?>(null) }
    val known = LocalKnownPeople.current
    FormSheet(L("Offrir"), onClose, onConfirm = {
        val name = draft.recipientName.trim()
        if (onConfirm(draft.copy(recipientName = name)) && name.isNotEmpty()) {
            known?.remember(listOf(TastingCompanion(name, recipient?.takeIf { it.name == name }?.thumbnail)), PersonRole.RECIPIENT)
        }
    }) {
        FormSection {
            FormRow {
                FormLabel(L("Date"), "calendar", Modifier.weight(1f))
                DateField(draft.date) { draft = draft.copy(date = it) }
            }
            PersonField(PersonRole.RECIPIENT, draft.recipientName, { draft = draft.copy(recipientName = it) }, divider = false, onPick = { recipient = it }) {
                FormLabel(L("Destinataire"), "person")
            }
        }
    }
}

/** Who recommended the bottle, and what they said. */
@Composable
fun RecommendationSheet(initial: RecommendationDraft, contact: TastingCompanion?, onClose: () -> Unit, onConfirm: suspend (TastingCompanion?, String?) -> Boolean) {
    var draft by remember { mutableStateOf(initial) }
    var selected by remember { mutableStateOf(contact) }
    val known = LocalKnownPeople.current
    FormSheet(L("Conseillé par un ami"), onClose, onConfirm = {
        val name = draft.recommenderName.trim()
        val person = if (name.isEmpty()) null else TastingCompanion(name, selected?.takeIf { it.name == name }?.thumbnail ?: known?.portrait(name))
        if (onConfirm(person, draft.comment.ifEmpty { null }) && person != null && person != contact) known?.remember(listOf(person), PersonRole.RECOMMENDER)
    }) {
        FormSection {
            PersonField(PersonRole.RECOMMENDER, draft.recommenderName, { draft = draft.copy(recommenderName = it) }, initial.recommenderName, onPick = { selected = it }) {
                FormLabel(L("Conseillé par"), "person.badge.plus")
            }
            NotesRow(L("Commentaires"), draft.comment, L("Vos impressions, arômes, accords...")) { draft = draft.copy(comment = it) }
        }
    }
}

/** Edits a single field without sending the rest of the tasting or of the bottle: an emptied field takes the giver away. */
@Composable
fun WinePeopleSheet(target: PeopleTarget, contacts: List<TastingCompanion>, onClose: () -> Unit, onConfirm: suspend (List<TastingCompanion>) -> Boolean) {
    val known = LocalKnownPeople.current
    val isGroup = target == PeopleTarget.COMPANY
    var name by remember { mutableStateOf(if (isGroup) "" else contacts.firstOrNull()?.name.orEmpty()) }
    var giver by remember { mutableStateOf(contacts.firstOrNull().takeIf { !isGroup }) }
    var people by remember { mutableStateOf(if (isGroup) contacts else emptyList()) }
    val focus = remember { FocusRequester() }
    val candidate = name.trim()
    fun typedPerson() = TastingCompanion(candidate, giver?.takeIf { it.name == candidate }?.thumbnail ?: known?.portrait(candidate))
    val everyone = when {
        candidate.isEmpty() -> people
        !isGroup -> listOf(typedPerson())
        candidate in people.names -> people
        else -> people + typedPerson()
    }
    fun addTyped() {
        people = everyone
        name = ""
    }
    LaunchedEffect(Unit) { focus.requestFocus() }
    FormSheet(target.title, onClose, enabled = everyone != contacts, onConfirm = {
        if (onConfirm(everyone)) known?.remember(everyone.filter { it !in contacts }, target.role)
    }) {
        FormSection {
            PersonRow(
                target.role, if (isGroup) people.names else listOf(candidate),
                onTap = { person ->
                    // What was typed only looked for the person: it leaves with the tap.
                    if (isGroup) {
                        people = people.toggling(person)
                        name = ""
                    } else {
                        giver = person.takeIf { candidate != it.name }
                        name = giver?.name.orEmpty()
                    }
                },
                typed = candidate, settled = giver?.name.orEmpty(), divider = people.isNotEmpty(),
            ) {
                PlainTextField(name, { name = it }, L("Nom"), Modifier.weight(1f), capitalization = KeyboardCapitalization.Words, focusRequester = focus, onDone = { if (isGroup) addTyped() })
                ContactsButton { picked ->
                    val contact = known?.completed(picked) ?: picked
                    if (isGroup) {
                        // A name begun to look for this very contact is not somebody else.
                        if (matchesName(contact.name, candidate)) name = "" else addTyped()
                        people = people.selecting(contact)
                    } else {
                        giver = contact
                        name = contact.name
                    }
                }
                if (isGroup) Icon(
                    Symbol("plus.circle"), L("Ajouter"), Modifier.size(28.dp).plainClickable(candidate.isNotEmpty()) { addTyped() },
                    tint = if (candidate.isEmpty()) Vinarium.colors.tertiaryLabel else Vinarium.colors.label,
                )
            }
            people.forEachIndexed { index, person -> key(person.name) { CompanionRow(person, index < people.lastIndex) { people = people.filter { it.name != person.name } } } }
        }
    }
}

@Preview
@Composable
private fun BottleSheetsPreview() = PreviewSurface {
    CompositionLocalProvider(LocalKnownPeople provides KnownPeople.preview()) { ConsumptionSheet(listOf(TastingCompanion("Camille Roy")), {}) { true } }
}
