package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.JournalDay
import com.polyforms.vinarium.features.cellar.JournalRow
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.bestPattern
import com.polyforms.vinarium.shared.components.atoms.CellarTag
import com.polyforms.vinarium.shared.components.atoms.MemberTag
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.day
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/** One day of the journal, its movements on one card (`JournalEventList.swift`). */
@Composable
fun JournalDayCard(
    day: JournalDay, modifier: Modifier = Modifier,
    /** The cellar the journal is titled after, which its rows do not repeat. */
    cellarID: String? = null, onOpen: (HistoryEvent) -> Unit,
) = Column(modifier, Arrangement.spacedBy(9.dp)) {
    val ground = if (Vinarium.colors.isDark) Color(0xFF2C2C2E) else Color.White
    Text(title(day.date), Modifier.padding(start = 4.dp).semantics { heading() }, style = Vinarium.type.headline, color = Vinarium.colors.label)
    Column(Modifier.clip(RoundedCornerShape(22.dp)).background(ground)) {
        for (row in day.rows) key(row.id) {
            if (row !== day.rows.first()) VinariumDivider(Modifier.padding(start = 48.dp))
            var isChoosing by remember { mutableStateOf(false) }
            CellarActivityRow(
                row.wine, ground, isFirst = row === day.rows.first(), isLast = row === day.rows.last(),
                Modifier.clickable(role = Role.Button) { if (row.bottles.size > 1) isChoosing = true else onOpen(row.wine) }, exitCount = row.bottles.size,
            ) { Caption(row, showsCellar = cellarID == null || row.cellarID != cellarID) }
            if (isChoosing) BottleChooser(row, { isChoosing = false }, onOpen)
        }
    }
}

private fun title(date: LocalDate): String {
    val today = LocalDate.now()
    return when (date) {
        today -> L("Aujourd’hui")
        today.minusDays(1) -> L("Hier")
        else -> DateTimeFormatter.ofPattern(bestPattern(Locale.getDefault(), if (date.year == today.year) "dMMMM" else "dMMMMy"), Locale.getDefault()).format(date)
    }
}

/** The bottles of one line, each with its slot and its time. */
@Composable
private fun BottleChooser(row: JournalRow, onDismiss: () -> Unit, onOpen: (HistoryEvent) -> Unit) = AlertDialog(
    onDismiss, confirmButton = { TextButton(onDismiss) { Text(L("Annuler")) } }, title = { Text(row.wine.name, style = Vinarium.type.title3) },
    text = {
        Column(Modifier.verticalScroll(rememberScrollState())) {
            row.bottles.forEachIndexed { index, bottle ->
                Text(
                    "${index + 1} · ${bottle.place.text} · ${bottle.time}",
                    Modifier.fillMaxWidth().clickable(role = Role.Button) {
                        onDismiss()
                        onOpen(bottle)
                    }.padding(vertical = 13.dp), style = Vinarium.type.body, color = Vinarium.colors.accent,
                )
            }
        }
    },
)

/** On a tight row an everyday name stays whole and the cellar is cut, its colour still tells it apart. */
@Composable
private fun Caption(row: JournalRow, showsCellar: Boolean) {
    val ink = if (Vinarium.colors.isDark) Color(0xFFC5C5CE) else Color(0xFF5D5D66)
    val name = row.wine.memberName
    Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
        if (name != null) MemberTag(name, if (name.length < 9) Modifier else Modifier.weight(1f, fill = false))
        if (showsCellar && row.cellar != null) CellarTag(row.cellar, row.cellarID, Modifier.weight(1f, fill = false))
        for (slot in row.slots.take(2)) SlotTag(slot, size = SlotTagSize.COMPACT, ink = ink)
    }
}

@Preview
@Composable
private fun JournalDayCardPreview() = PreviewSurface { JournalDayCard(JournalDay.group(CellarFixtures.history().events)[0], Modifier.padding(16.dp)) {} }
