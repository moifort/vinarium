package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.settings.ChangelogVersion
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.molecules.LabeledInfoRow
import com.polyforms.vinarium.shared.components.styles.Chevron
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.FormPage
import java.time.Instant
import java.time.format.FormatStyle

@Composable
fun ChangelogListPage(
    /** Null while nothing was read. */
    entries: List<ChangelogVersion>?,
    isLoaded: Boolean,
    onOpen: (ChangelogVersion) -> Unit,
    onRefresh: suspend () -> Unit,
    onBack: () -> Unit,
) {
    val colors = Vinarium.colors
    FormPage(L("Version & changelog"), onBack, onRefresh = onRefresh) {
        when {
            !isLoaded -> Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = colors.secondaryLabel)
            }
            // A failed read shows nothing, and a pull tries again.
            entries == null -> Unit
            entries.isEmpty() -> Text(
                L("Aucune entrée"),
                Modifier.align(Alignment.CenterHorizontally),
                style = Vinarium.type.headline,
                color = colors.secondaryLabel,
            )
            else -> FormSection {
                entries.forEachIndexed { index, entry ->
                    FormRow(divider = index < entries.lastIndex, onClick = { onOpen(entry) }) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Row {
                                Text(entry.version, Modifier.weight(1f).alignByBaseline(), style = Vinarium.type.headline, color = colors.label)
                                entry.dateText(FormatStyle.MEDIUM)?.let {
                                    Text(it, Modifier.alignByBaseline(), style = Vinarium.type.caption, color = colors.secondaryLabel)
                                }
                            }
                            Text(
                                entry.notes.firstOrNull().orEmpty(),
                                style = Vinarium.type.subheadline,
                                color = colors.secondaryLabel,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        Chevron()
                    }
                }
            }
        }
    }
}

@Composable
fun ChangelogDetailPage(entry: ChangelogVersion, onBack: () -> Unit) {
    val colors = Vinarium.colors
    FormPage(entry.version, onBack) {
        FormSection {
            LabeledInfoRow(L("Date"), entry.dateText(FormatStyle.LONG) ?: L("Non publiée"), "calendar", divider = false)
        }
        if (entry.notes.isNotEmpty()) {
            FormSection(L("Notes")) {
                entry.notes.forEachIndexed { index, note ->
                    FormRow(divider = index < entry.notes.lastIndex) {
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Box(Modifier.padding(top = 9.dp).size(5.dp).background(colors.tertiaryLabel, CircleShape))
                            Text(note, style = Vinarium.type.body, color = colors.label)
                        }
                    }
                }
            }
        }
    }
}

@Preview
@Composable
private fun ChangelogListPagePreview() = PreviewSurface {
    ChangelogListPage(listOf(ChangelogVersion("1.0", Instant.EPOCH, listOf("Première version."))), true, {}, {}, {})
}

@Preview
@Composable
private fun ChangelogDetailPagePreview() = PreviewSurface {
    ChangelogDetailPage(ChangelogVersion("1.0", null, listOf("Première version.", "Import et export."))) {}
}
