package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.wines.LocalKnownPeople
import com.polyforms.vinarium.features.wines.PersonRole
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.TastingDraft
import com.polyforms.vinarium.features.wines.WineContactPhotos
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.features.wines.WineEditFields
import com.polyforms.vinarium.features.wines.WineEditSubmission
import com.polyforms.vinarium.features.wines.suggested
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.atoms.ConfirmButton
import com.polyforms.vinarium.shared.components.atoms.InteractiveStarRating
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Chevron
import com.polyforms.vinarium.shared.components.styles.FieldRow
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.TextLink
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.DateField
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.SheetBar
import java.time.Instant

/** Every record of a bottle in one form: one screen, one save. */
@Composable
fun WineEditForm(
    initial: WineEditFields,
    photos: WineContactPhotos,
    search: suspend (String) -> List<PlaceSuggestion>,
    onClose: () -> Unit,
    /** True once saved. */
    onSave: suspend (WineEditSubmission) -> Boolean,
) {
    var fields by remember { mutableStateOf(initial) }
    var giver by remember { mutableStateOf(photos.giver) }
    var recommender by remember { mutableStateOf(photos.recommender) }
    var recipient by remember { mutableStateOf<TastingCompanion?>(null) }
    var isPickingPlace by remember { mutableStateOf(false) }
    val known = LocalKnownPeople.current
    val isWine = fields.beverageType == BeverageType.WINE

    /** The person a field names: the one picked, or the portrait already known under that very name. */
    fun person(name: String?, picked: TastingCompanion?): TastingCompanion? =
        name?.trim()?.ifEmpty { null }?.let { TastingCompanion(it, picked?.takeIf { p -> p.name == it }?.thumbnail ?: known?.portrait(it)) }

    suspend fun save() {
        val people = WineContactPhotos(person(fields.giftedBy, giver), person(fields.recommendation.recommenderName, recommender))
        val received = person(fields.gift?.recipientName, recipient)
        // The names travel as they are matched afterwards, without the keyboard's spaces.
        val sent = fields.copy(
            giftedBy = people.giver?.name.orEmpty(), recommendation = fields.recommendation.copy(recommenderName = people.recommender?.name.orEmpty()),
            gift = fields.gift?.copy(recipientName = received?.name.orEmpty()),
        )
        if (!onSave(WineEditSubmission(sent, sent.change(initial), people))) return
        // Only the people this form changed, or gave a new portrait, come first next time.
        fun remember(person: TastingCompanion?, was: String?, role: PersonRole) {
            if (person != null && (person.name != was || person.thumbnail != known?.portrait(person.name))) known?.remember(listOf(person), role)
        }
        remember(people.giver, initial.giftedBy, PersonRole.GIVER)
        remember(people.recommender, initial.recommendation.recommenderName, PersonRole.RECOMMENDER)
        remember(received, initial.gift?.recipientName, PersonRole.RECIPIENT)
        known?.remember(sent.tasting.contacts.filter { it !in initial.tasting.contacts }, PersonRole.COMPANION)
    }

    Column(Modifier.fillMaxWidth().fillMaxHeight(0.96f).imePadding()) {
        SheetBar(leading = { ToolbarIconButton(L("Annuler"), "xmark", onClick = onClose) }) { ConfirmButton(L("Enregistrer"), fields.name.isNotBlank()) { save() } }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).navigationBarsPadding().padding(top = 4.dp, bottom = 32.dp), Arrangement.spacedBy(26.dp)) {
            FormSection(L("Informations principales")) {
                FormTextRow(L("Nom"), "wineglass", fields.name) { fields = fields.copy(name = it) }
                FormChoiceRow(L("Type"), "square.grid.2x2", fields.beverageType, BeverageType.entries, { it.label }) {
                    // A subtype inherited from another kind of drink no longer makes sense.
                    fields = fields.copy(beverageType = it, subtype = fields.subtype?.takeIf { own -> own in BeverageSubtype.allowed(it) })
                }
                if (isWine) FormChoiceRow(L("Couleur"), "paintpalette", fields.color, WineColor.entries, { it.label }) { fields = fields.copy(color = it) }
                FormChoiceRow(L("Sous-type"), "tag", fields.subtype, listOf(null) + BeverageSubtype.allowed(fields.beverageType), { it?.label(fields.beverageType) ?: L("Aucun") }) { fields = fields.copy(subtype = it) }
                FormTextRow(fields.beverageType.producerLabel, "building.2", fields.producer) { fields = fields.copy(producer = it) }
                if (isWine) FormTextRow(L("Cuvée"), "signature", fields.cuvee) { fields = fields.copy(cuvee = it) }
                FormTextRow(L("Millésime"), "calendar", fields.vintage, L("Année"), KeyboardType.Number, divider = false) { fields = fields.copy(vintage = it) }
            }
            FormSection(L("Origine")) {
                if (isWine) FormTextRow(L("Appellation"), "seal", fields.appellation) { fields = fields.copy(appellation = it) }
                FormTextRow(L("Région"), "map", fields.region) { fields = fields.copy(region = it) }
                FormTextRow(L("Pays"), "globe.europe.africa", fields.country) { fields = fields.copy(country = it) }
                if (isWine) FormTextRow(L("Classification"), "rosette", fields.classification) { fields = fields.copy(classification = it) }
                // Picked on a map rather than typed; nothing is written until the form is saved.
                FormRow(divider = false, onClick = { isPickingPlace = true }) {
                    Title(L("Lieu de dégustation"), "place.fill")
                    Text(
                        fields.place?.name ?: L("Aucun lieu"), Modifier.weight(1f), style = Vinarium.type.body, textAlign = TextAlign.End, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        color = if (fields.place == null) Vinarium.colors.secondaryLabel else Vinarium.colors.label,
                    )
                    Chevron()
                }
            }
            FormSection(L("Détails")) {
                if (isWine) FormTextRow(L("Cépages"), "leaf", fields.grapeVarieties) { fields = fields.copy(grapeVarieties = it) }
                FormTextRow(L("Degré"), "drop", fields.alcoholContent, "0", KeyboardType.Decimal, L("% vol")) { fields = fields.copy(alcoholContent = it) }
                if (fields.beverageType.showsPrice) FormTextRow(L("Prix"), "eurosign.circle", fields.purchasePrice, "0", KeyboardType.Decimal, Money.symbol) { fields = fields.copy(purchasePrice = it) }
                DateRow(L("Date d'achat"), "cart", fields.purchaseDate, { fields.suggestedPurchaseDate }, divider = false, canClear = true) { fields = fields.copy(purchaseDate = it) }
            }
            if (isWine) FormSection(L("Garde")) {
                FormTextRow(L("À partir de"), "hourglass.bottomhalf.filled", fields.drinkFrom, L("Année"), KeyboardType.Number) { fields = fields.copy(drinkFrom = it) }
                FormTextRow(L("Jusqu'à"), "hourglass.tophalf.filled", fields.drinkUntil, L("Année"), KeyboardType.Number, divider = false) { fields = fields.copy(drinkUntil = it) }
            }
            FormSection(L("Dégustation")) {
                val tasting = fields.tasting
                fun taste(change: TastingDraft) { fields = fields.copy(tasting = change) }
                FormRow {
                    Column(Modifier.padding(vertical = 4.dp), Arrangement.spacedBy(8.dp)) {
                        FormLabel(L("Note"), "star")
                        InteractiveStarRating(tasting.rating) { taste(fields.tasting.copy(rating = it)) }
                    }
                }
                DateRow(L("Dégustée le"), "calendar", tasting.consumedDate, Instant::now) { taste(tasting.copy(consumedDate = it)) }
                CompanionsRows(tasting.contacts, divider = true, ink = Vinarium.colors.label) { taste(fields.tasting.copy(contacts = it)) }
                NotesRow(L("Commentaires"), tasting.tastingNotes, L("Vos impressions, arômes, accords...")) { taste(tasting.copy(tastingNotes = it)) }
            }
            FormSection(L("Cadeau")) {
                PersonField(PersonRole.GIVER, fields.giftedBy, { fields = fields.copy(giftedBy = it) }, initial.giftedBy, divider = false, onPick = { giver = it }) { Title(L("Offert par"), "gift") }
            }
            fields.gift?.let { gift ->
                FormSection(L("Bouteille offerte")) {
                    PersonField(PersonRole.RECIPIENT, gift.recipientName, { fields = fields.copy(gift = fields.gift?.copy(recipientName = it)) }, initial.gift?.recipientName.orEmpty(), onPick = { recipient = it }) {
                        Title(L("Offert à"), "gift")
                    }
                    DateRow(L("Offert le"), "calendar", gift.date, Instant::now, divider = false) { fields = fields.copy(gift = gift.copy(date = it ?: gift.date)) }
                }
            }
            FormSection(L("Recommandation")) {
                val said = fields.recommendation
                PersonField(PersonRole.RECOMMENDER, said.recommenderName, { fields = fields.copy(recommendation = fields.recommendation.copy(recommenderName = it)) }, initial.recommendation.recommenderName, onPick = { recommender = it }) {
                    Title(L("Conseillé par"), "person.badge.plus")
                }
                NotesRow(L("Commentaire"), said.comment, L("Ce qu'on vous en a dit"), minLines = 2, maxLines = 5) { fields = fields.copy(recommendation = said.copy(comment = it)) }
            }
            FormSection(L("Notes")) { FieldRow(fields.notes, { fields = fields.copy(notes = it) }, L("Notes"), divider = false, singleLine = false, minLines = 3) }
        }
    }
    Sheet(isPickingPlace, { isPickingPlace = false }, ground = Vinarium.colors.background) {
        LocationEditorSheet(search, { isPickingPlace = false }) {
            fields = fields.copy(place = it)
            isPickingPlace = false
        }
    }
}

@Composable
private fun Title(title: String, symbol: String) = FormLabel(title, symbol, ink = Vinarium.colors.label, tint = Vinarium.colors.accent)

@Composable
internal fun FormTextRow(title: String, symbol: String, value: String, placeholder: String = title, keyboard: KeyboardType = KeyboardType.Text, unit: String? = null, divider: Boolean = true, focus: FocusRequester? = null, onChange: (String) -> Unit) = FormRow(divider = divider) {
    Title(title, symbol)
    PlainTextField(value, onChange, placeholder, Modifier.weight(1f).semantics { contentDescription = title }, keyboardType = keyboard, textAlign = TextAlign.End, focusRequester = focus)
    if (unit != null) Text(unit, style = Vinarium.type.body, color = Vinarium.colors.secondaryLabel)
}

/** A `Picker` of a form: its value at the end, which opens the choices. */
@Composable
internal fun <T> FormChoiceRow(title: String, symbol: String, value: T, choices: List<T>, label: (T) -> String, divider: Boolean = true, onChange: (T) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    FormRow(divider = divider, onClick = { isOpen = true }) {
        Title(title, symbol)
        Spacer(Modifier.weight(1f))
        Box {
            Row(horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(label(value), style = Vinarium.type.body, color = Vinarium.colors.secondaryLabel, maxLines = 1)
                Icon(Symbol("chevron.down"), null, Modifier.size(20.dp), tint = Vinarium.colors.secondaryLabel)
            }
            MenuEntries(choices.map { choice -> MenuEntry.Item(label(choice), checked = choice == value) { onChange(choice) } }, isOpen) { isOpen = false }
        }
    }
}

@Composable
private fun DateRow(title: String, symbol: String, date: Instant?, suggested: () -> Instant, divider: Boolean = true, canClear: Boolean = false, onChange: (Instant?) -> Unit) = FormRow(divider = divider) {
    Title(title, symbol)
    Spacer(Modifier.weight(1f))
    if (date == null) TextLink(L("Ajouter")) { onChange(suggested()) }
    else {
        DateField(date) { onChange(it) }
        if (canClear) Icon(Symbol("xmark.circle.fill"), "${L("Supprimer")}, $title", Modifier.size(24.dp).plainClickable { onChange(null) }, tint = Vinarium.colors.secondaryLabel)
    }
}

@Preview
@Composable
private fun WineEditFormPreview() = PreviewSurface { WineEditForm(WineDetailFixtures.fields, WineContactPhotos(), { emptyList() }, {}) { true } }
