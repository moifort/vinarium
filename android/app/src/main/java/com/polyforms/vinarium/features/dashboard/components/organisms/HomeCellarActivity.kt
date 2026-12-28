package com.polyforms.vinarium.features.dashboard.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.organisms.ActivityRowStyle
import com.polyforms.vinarium.features.cellar.components.organisms.CellarActivityRow
import com.polyforms.vinarium.features.dashboard.DashboardFixtures
import com.polyforms.vinarium.features.dashboard.HistoryEvent
import com.polyforms.vinarium.features.dashboard.MovementPeriod
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeSectionHeader
import com.polyforms.vinarium.features.dashboard.dayLabel
import com.polyforms.vinarium.features.dashboard.home
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CellarTag
import com.polyforms.vinarium.shared.components.atoms.MemberTag
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.styles.FitsOrElse
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.day

/**
 * The latest placements and removals share a timeline, a period written once above its first move
 * (`HomeCellarActivity.swift`). The exact day is only read out.
 */
@Composable
fun HomeCellarActivity(events: List<HistoryEvent>, modifier: Modifier = Modifier, onSeeAll: () -> Unit, onOpen: (String) -> Unit) = Column(modifier, Arrangement.spacedBy(8.dp)) {
    val openings = MovementPeriod.openings(events)
    HomeSectionHeader(L("Activité récente de la cave"), onTapped = onSeeAll)
    Column(Modifier.padding(horizontal = 20.dp).clip(RoundedCornerShape(18.dp)).background(homeTile)) {
        events.forEachIndexed { index, event ->
            if (index > 0) VinariumDivider(Modifier.padding(start = 48.dp))
            CellarActivityRow(
                event, homeTile, isFirst = index == 0, isLast = index == events.lastIndex,
                Modifier.plainClickable { onOpen(event.wineID) }.semantics(mergeDescendants = true) { stateDescription = dayLabel(event.date.day, spoken = true) },
                style = ActivityRowStyle.Compact(openings[index]?.title),
            ) { Caption(event) }
        }
    }
}

/** The ground of the home's tiles. */
val homeTile: Color
    @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) Color(0xFF1C1C1E) else Color(0xFFF6F5F6)

/** One line while everything fits; else the member takes a line of their own. */
@Composable
private fun Caption(event: HistoryEvent) {
    val member = event.memberName
    if (member == null) return Place(event)
    val line = @Composable {
        Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
            MemberTag(member)
            Place(event)
        }
    }
    FitsOrElse(line) { fits ->
        if (fits) line() else Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            MemberTag(member)
            Place(event)
        }
    }
}

/** Only the names give way: the slot stays whole. */
@Composable
private fun Place(event: HistoryEvent) = Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
    val place = event.place
    if (place is BottlePlace.Cellar) return@Row CellarTag(place.text, event.cellar?.id)
    event.cellar?.let { CellarTag(it.name, it.id, Modifier.weight(1f, fill = false)) }
    if (place.text.isNotEmpty()) SlotTag(place, size = SlotTagSize.COMPACT, ink = Vinarium.colors.secondaryLabel)
}

@Preview(showBackground = true)
@Composable
private fun HomeCellarActivityPreview() = PreviewSurface { HomeCellarActivity(DashboardFixtures.home.recent, onSeeAll = {}) {} }
