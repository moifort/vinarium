package com.polyforms.vinarium.features.cellar.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.JournalDay
import com.polyforms.vinarium.features.cellar.JournalFilter
import com.polyforms.vinarium.features.cellar.components.organisms.CloseDisc
import com.polyforms.vinarium.features.cellar.components.organisms.JournalDayCard
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.SegmentedControl
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface

@Immutable
data class JournalContent(
    /** The cellar's name, or all of them. */
    val title: String,
    /** What the filter leaves. */
    val days: List<JournalDay>,
    val filter: JournalFilter = JournalFilter.ALL,
    val isLoading: Boolean = false,
    val hasFailed: Boolean = false,
    /** Movements exist, whatever the filter. */
    val hasMovements: Boolean = true,
    /** More pages: read as their place comes on screen, or asked by hand once two brought nothing the filter keeps. */
    val hasMore: Boolean = false,
    val waitsForMore: Boolean = false,
    /** The cellar the rows do not repeat. */
    val cellarID: String? = null,
)

sealed interface JournalAction {
    data class Filter(val filter: JournalFilter) : JournalAction
    data class Open(val event: HistoryEvent) : JournalAction
    data object More : JournalAction
    data object ResumeMore : JournalAction
    data object Retry : JournalAction
    data object Close : JournalAction
}

/** The movements of one cellar, or of them all, under its name (`JournalScreen.swift`). */
@Composable
fun JournalPage(content: JournalContent, list: LazyListState = rememberLazyListState(), onRefresh: suspend () -> Unit = {}, onAction: (JournalAction) -> Unit) = Column(Modifier.fillMaxSize().background(moveSheetGround)) {
    Column(Modifier.padding(start = 20.dp, end = 20.dp, top = 18.dp, bottom = 4.dp), Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(content.title, Modifier.weight(1f).semantics { heading() }, style = Vinarium.type.title2.copy(fontWeight = FontWeight.Bold), color = Vinarium.colors.label, maxLines = 2, overflow = TextOverflow.Ellipsis)
            CloseDisc { onAction(JournalAction.Close) }
        }
        SegmentedControl(JournalFilter.entries, content.filter, JournalFilter::label) { onAction(JournalAction.Filter(it)) }
    }
    PullToRefreshSurface(onRefresh) {
        LazyColumn(Modifier.fillMaxSize(), list, PaddingValues(start = 16.dp, end = 16.dp, top = 18.dp, bottom = 40.dp), verticalArrangement = Arrangement.spacedBy(22.dp)) {
            items(content.days, key = { it.date.toString() }) { day -> JournalDayCard(day, cellarID = content.cellarID) { onAction(JournalAction.Open(it)) } }
            item("tail") { Box(Modifier.fillMaxWidth(), Alignment.Center) { Tail(content, onAction) } }
        }
    }
}

@Composable
private fun Tail(content: JournalContent, onAction: (JournalAction) -> Unit) {
    when {
        content.hasFailed -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text(L(if (content.days.isEmpty()) "Journal indisponible" else "Suite du journal indisponible"), style = Vinarium.type.body, color = Vinarium.colors.label)
            TextButton({ onAction(JournalAction.Retry) }) { Text(L("Réessayer")) }
        }
        content.isLoading -> Spinner()
        content.hasMore && content.waitsForMore -> TextButton({ onAction(JournalAction.ResumeMore) }) { Text(L("Voir plus")) }
        content.hasMore -> {
            LaunchedEffect(content.days, content.filter) { onAction(JournalAction.More) }
            Spinner()
        }
        content.days.isEmpty() -> Column(Modifier.padding(top = 60.dp), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
            Icon(Symbol("clock.arrow.circlepath"), null, Modifier.size(48.dp), tint = Vinarium.colors.secondaryLabel)
            Text(
                L(when (content.filter) { JournalFilter.ALL -> "Aucun mouvement"; JournalFilter.ENTRIES -> "Aucune entrée"; JournalFilter.EXITS -> "Aucune sortie" }),
                style = Vinarium.type.title2.copy(fontWeight = FontWeight.Bold), color = Vinarium.colors.label, textAlign = TextAlign.Center,
            )
            if (content.hasMovements) TextButton({ onAction(JournalAction.Filter(JournalFilter.ALL)) }) { Text(L("Tout afficher")) }
            else Text(L("Les entrées et sorties de bouteilles apparaîtront ici."), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center)
        }
    }
}

@Composable
private fun Spinner() = CircularProgressIndicator(Modifier.size(22.dp), color = Vinarium.colors.secondaryLabel, strokeWidth = 2.5.dp)

@Preview
@Composable
private fun JournalPagePreview() = PreviewSurface { JournalPage(JournalContent(L("Toutes les caves"), JournalDay.group(CellarFixtures.history().events))) {} }
