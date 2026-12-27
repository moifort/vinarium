package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.PeopleTarget
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.WineAction
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.features.wines.components.molecules.ActionTileKind
import com.polyforms.vinarium.features.wines.components.molecules.PlaceTile
import com.polyforms.vinarium.features.wines.components.molecules.WineActionTile

private sealed interface Card {
    data object Cellar : Card
    data object Price : Card
    data object Place : Card
    data class Person(val kind: ActionTileKind) : Card
}

private fun WineDetailContent.contacts(kind: ActionTileKind): List<TastingCompanion> = when (kind) {
    ActionTileKind.COMPANY -> company
    ActionTileKind.GIVER -> listOfNotNull(giver)
    ActionTileKind.RECOMMENDATION -> listOfNotNull(recommendation?.person)
    ActionTileKind.PLACE, ActionTileKind.ATTACHMENT -> emptyList()
}

private val people = listOf(ActionTileKind.COMPANY, ActionTileKind.GIVER, ActionTileKind.RECOMMENDATION)

/**
 * What is known of the bottle, above its history: the cellar, the price, the place and a lone person go
 * two to a row, the last one alone across its own. Several people share the row after them.
 */
@Composable
fun WineSummaryCards(content: WineDetailContent, modifier: Modifier = Modifier, onAction: (WineAction) -> Unit) {
    val named = people.filter { content.contacts(it).isNotEmpty() }.map(Card::Person)
    val known = buildList {
        if (content.slot != null) add(Card.Cellar)
        if (content.priceTrend != null) add(Card.Price)
        if (content.hasLocation) add(Card.Place)
        if (named.size == 1) addAll(named)
    }
    val rows = known.chunked(2) + if (named.size > 1) listOf(named) else emptyList()
    if (rows.isEmpty()) return
    Column(modifier, Arrangement.spacedBy(8.dp)) {
        for (row in rows) key(row.first()) {
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min).heightIn(min = 112.dp), Arrangement.spacedBy(8.dp)) {
                for (card in row) key(card) {
                    val place = Modifier.weight(1f).fillMaxHeight()
                    when (card) {
                        Card.Cellar -> CellarStockTile(content.slot!!.stocks, place, content.slot.status) { onAction(WineAction.Move) }
                        Card.Price -> PriceTrendCard(content.priceTrend!!, place) { onAction(WineAction.ShowPrice) }
                        Card.Place -> PlaceTile(content.placeName, content.place, place, isWide = row.size == 1, canEdit = content.canEdit) {
                            onAction(if (content.place != null) WineAction.ShowLocation else WineAction.EditLocation)
                        }
                        is Card.Person -> Tile(card.kind, content, place, compact = row.size == 3, onAction)
                    }
                }
            }
        }
    }
}

/** What is still empty is a shortcut below the comments, alongside the file picker: four go two by two, five as three then two. */
@Composable
fun WineShortcuts(content: WineDetailContent, modifier: Modifier = Modifier, onAction: (WineAction) -> Unit) {
    val tiles = buildList {
        for (kind in people) if (content.contacts(kind).isEmpty() && (kind == ActionTileKind.COMPANY || content.canEdit)) add(kind)
        if (content.canEdit && !content.hasLocation) add(ActionTileKind.PLACE)
        if (content.canEdit && (content.attachments.size < 5 || content.isUploading)) add(ActionTileKind.ATTACHMENT)
    }
    if (tiles.isEmpty()) return
    Column(modifier, Arrangement.spacedBy(8.dp)) {
        for (row in tiles.chunked(if (tiles.size > 3) (tiles.size + 1) / 2 else tiles.size)) {
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), Arrangement.spacedBy(8.dp)) {
                for (kind in row) key(kind) { Tile(kind, content, Modifier.weight(1f).fillMaxHeight(), compact = row.size == 3, onAction) }
                // Alone, it keeps the width of a third.
                if (row.size == 1) Spacer(Modifier.weight(2f))
            }
        }
    }
}

@Composable
private fun Tile(kind: ActionTileKind, content: WineDetailContent, modifier: Modifier, compact: Boolean, onAction: (WineAction) -> Unit) {
    val contacts = content.contacts(kind)
    val isUploading = kind == ActionTileKind.ATTACHMENT && content.isUploading
    val isReadOnly = contacts.isNotEmpty() && kind != ActionTileKind.COMPANY && !content.canEdit
    WineActionTile(
        kind, modifier, contacts, compact, isUploading,
        isFilled = kind == ActionTileKind.RECOMMENDATION && content.recommendation?.comment != null, enabled = !isUploading && !isReadOnly,
    ) {
        onAction(
            when (kind) {
                ActionTileKind.GIVER -> WineAction.AddPeople(PeopleTarget.GIVER)
                ActionTileKind.RECOMMENDATION -> WineAction.EditRecommendation
                ActionTileKind.COMPANY -> WineAction.AddPeople(PeopleTarget.COMPANY)
                ActionTileKind.PLACE -> WineAction.EditLocation
                ActionTileKind.ATTACHMENT -> WineAction.AddAttachment
            },
        )
    }
}

@Preview(showBackground = true)
@Composable
private fun WineQuickActionsPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(28.dp)) {
        WineSummaryCards(WineDetailFixtures.complete) {}
        WineShortcuts(WineDetailFixtures.bare) {}
    }
}
