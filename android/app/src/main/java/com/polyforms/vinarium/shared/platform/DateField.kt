package com.polyforms.vinarium.shared.platform

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.SelectableDates
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.day
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/** `DatePicker(displayedComponents: .date)`: the day in a grey capsule, which opens a calendar stopping at today. The time of day stays. */
@Composable
fun DateField(date: Instant, modifier: Modifier = Modifier, onChange: (Instant) -> Unit) = DateChoice(date, onChange) { open ->
    val words = remember(date) { DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM).withLocale(Locale.getDefault()).format(date.day) }
    Box(
        modifier.clip(CircleShape).background(Vinarium.colors.tertiaryFill).clickable(role = Role.Button, onClick = open).heightIn(min = 36.dp).padding(horizontal = 12.dp),
        contentAlignment = Alignment.Center,
    ) { Text(words, style = Vinarium.type.body, color = Vinarium.colors.label, maxLines = 1) }
}

/** A calendar stopping at today, opened by whatever `field` draws. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DateChoice(date: Instant, onChange: (Instant) -> Unit, field: @Composable (open: () -> Unit) -> Unit) {
    var isPicking by remember { mutableStateOf(false) }
    field { isPicking = true }
    if (!isPicking) return
    val today = LocalDate.now()
    val state = rememberDatePickerState(
        initialSelectedDateMillis = date.day.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli(),
        selectableDates = object : SelectableDates {
            override fun isSelectableDate(utcTimeMillis: Long) = !Instant.ofEpochMilli(utcTimeMillis).atZone(ZoneOffset.UTC).toLocalDate().isAfter(today)
            override fun isSelectableYear(year: Int) = year <= today.year
        },
    )
    DatePickerDialog(
        onDismissRequest = { isPicking = false },
        confirmButton = {
            TextButton({
                isPicking = false
                state.selectedDateMillis?.let { onChange(date.on(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate())) }
            }) { Text(L("OK")) }
        },
        dismissButton = { TextButton({ isPicking = false }) { Text(L("Annuler")) } },
    ) { DatePicker(state) }
}

/** The same time on another day, never in the future. */
internal fun Instant.on(day: LocalDate): Instant {
    val zone = ZoneId.systemDefault()
    return minOf(day.atTime(atZone(zone).toLocalTime()).atZone(zone).toInstant(), maxOf(Instant.now(), this))
}

@Preview
@Composable
private fun DateFieldPreview() = PreviewSurface { DateField(Instant.ofEpochSecond(1_796_083_200), Modifier.padding(16.dp)) {} }
