package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.tooling.preview.Preview
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.scan.ScanFixtures
import com.polyforms.vinarium.features.scan.ScanReviewDraft
import com.polyforms.vinarium.features.scan.ScanReviewDraft.Field
import com.polyforms.vinarium.features.wines.components.organisms.FormChoiceRow
import com.polyforms.vinarium.features.wines.components.organisms.FormSheet
import com.polyforms.vinarium.features.wines.components.organisms.FormTextRow
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.styles.FormSection

private val groups = listOf(
    "Informations principales" to listOf(Field.NAME, Field.BEVERAGE_TYPE, Field.COLOR, Field.SUBTYPE, Field.PRODUCER, Field.CUVEE, Field.VINTAGE),
    "Origine" to listOf(Field.APPELLATION, Field.REGION, Field.COUNTRY, Field.CLASSIFICATION),
    "Détails" to listOf(Field.GRAPES, Field.ALCOHOL, Field.PRICE),
    "Garde" to listOf(Field.DRINK_FROM, Field.DRINK_UNTIL),
)

/**
 * Corrects some of the bottle's facts, or all of them, before it is saved. The page keeps its own
 * values until the sheet is confirmed (`ScanDetailsSheet.swift`).
 */
@Composable
fun ScanDetailsSheet(
    fields: Set<Field>,
    initial: ScanReviewDraft,
    /** What was read of the bottle, which the web search may complete while the sheet is up. */
    reading: ScanReviewDraft,
    onClose: () -> Unit,
    onConfirm: (ScanReviewDraft) -> Unit,
) {
    var draft by remember { mutableStateOf(initial) }
    var read by remember { mutableStateOf(reading) }
    LaunchedEffect(reading) {
        draft = draft.rebase(read, reading)
        read = reading
    }
    // A fact or two, asked for from their own tile: a low sheet, the keyboard ready.
    val isShort = fields.size <= 2
    val title = when {
        fields == setOf(Field.DRINK_FROM, Field.DRINK_UNTIL) -> L("Garde")
        fields.size == 1 -> fields.first().label(draft.beverageType)
        else -> L("Modifier la fiche")
    }
    val focus = remember { FocusRequester() }
    val firstTyped = fields.firstOrNull { it !in setOf(Field.BEVERAGE_TYPE, Field.COLOR, Field.SUBTYPE) }
    LaunchedEffect(Unit) { if (isShort && firstTyped != null) focus.requestFocus() }
    FormSheet(title, onClose, enabled = draft.name.isNotBlank(), onConfirm = { onConfirm(draft) }) {
        for ((name, all) in groups) {
            val shown = all.filter { it in fields && it.applies(draft.beverageType) }
            if (shown.isNotEmpty()) FormSection(if (isShort) null else L(name)) {
                for (field in shown) FactRow(field, draft, focus.takeIf { isShort && field == firstTyped }, divider = field != shown.last()) { draft = it }
            }
        }
    }
}

@Composable
private fun FactRow(field: Field, draft: ScanReviewDraft, focus: FocusRequester?, divider: Boolean, onChange: (ScanReviewDraft) -> Unit) {
    val type = draft.beverageType
    val title = field.label(type)
    @Composable
    fun text(value: String, keyboard: KeyboardType = KeyboardType.Text, unit: String? = null, change: (String) -> ScanReviewDraft) =
        FormTextRow(title, field.symbol, value, L("Ajouter"), keyboard, unit, divider, focus) { onChange(change(it)) }
    when (field) {
        Field.NAME -> text(draft.name) { draft.copy(name = it) }
        Field.BEVERAGE_TYPE -> FormChoiceRow(title, field.symbol, type, BeverageType.entries, { it.label }, divider) { onChange(draft.withType(it)) }
        Field.COLOR -> FormChoiceRow(title, field.symbol, draft.color, WineColor.entries, { it.label }, divider) { onChange(draft.copy(color = it)) }
        Field.SUBTYPE -> FormChoiceRow(title, field.symbol, draft.subtype, listOf(null) + BeverageSubtype.allowed(type), { it?.label(type) ?: L("Aucun") }, divider) { onChange(draft.copy(subtype = it)) }
        Field.PRODUCER -> text(draft.producer) { draft.copy(producer = it) }
        Field.CUVEE -> text(draft.cuvee) { draft.copy(cuvee = it) }
        Field.VINTAGE -> text(draft.vintage, KeyboardType.Number) { draft.copy(vintage = it) }
        Field.APPELLATION -> text(draft.appellation) { draft.copy(appellation = it) }
        Field.REGION -> text(draft.region) { draft.copy(region = it) }
        Field.COUNTRY -> text(draft.country) { draft.copy(country = it) }
        Field.CLASSIFICATION -> text(draft.classification) { draft.copy(classification = it) }
        Field.GRAPES -> text(draft.grapes) { draft.copy(grapes = it) }
        Field.ALCOHOL -> text(draft.alcohol, KeyboardType.Decimal, L("% vol")) { draft.copy(alcohol = it) }
        Field.PRICE -> text(draft.price, KeyboardType.Decimal, Money.symbol) { draft.copy(price = it) }
        Field.DRINK_FROM -> text(draft.drinkFrom, KeyboardType.Number) { draft.copy(drinkFrom = it) }
        Field.DRINK_UNTIL -> text(draft.drinkUntil, KeyboardType.Number) { draft.copy(drinkUntil = it) }
    }
}

@Preview
@Composable
private fun ScanDetailsSheetPreview() = PreviewSurface { ScanReviewDraft.of(ScanFixtures.wine).let { ScanDetailsSheet(Field.entries.toSet(), it, it, {}) {} } }
