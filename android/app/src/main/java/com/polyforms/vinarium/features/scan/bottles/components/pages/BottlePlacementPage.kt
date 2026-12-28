package com.polyforms.vinarium.features.scan.bottles.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.BottleToPlace
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanDock
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanSheet
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanTitle
import com.polyforms.vinarium.features.scan.bottles.components.organisms.CellarSlotGrid
import com.polyforms.vinarium.features.scan.bottles.components.organisms.WineLink
import com.polyforms.vinarium.features.scan.bottles.components.organisms.paddedSlot
import com.polyforms.vinarium.features.scan.bottles.content
import com.polyforms.vinarium.features.scan.bottles.placementID
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.components.organisms.WineHeroScene
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.atoms.WineCrateIcon
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry

private val HERO = 246.dp

/** One bottle of the batch to place, as its page draws it. */
data class PlacementContent(
    val bottle: BottleToPlace,
    val number: Int,
    val total: Int,
    val cellar: Cellar,
    /** The bottles placed at once: more than one for a case. */
    val count: Int = 1,
    val packing: Packing = Packing.Loose,
    val cellars: List<CellarSummary> = emptyList(),
    val shownCellar: CellarSummary? = null,
    /** The bottle already stands in a cellar: the reader came back to it. */
    val isPlaced: Boolean = false,
    val canGoBack: Boolean = false,
    val isPlacing: Boolean = false,
) {
    /** The cellar shown. */
    sealed interface Cellar {
        data object Loading : Cellar

        /** It could not be read. */
        data object Failed : Cellar
        data class Slots(val slots: List<List<String>>, val free: Set<String>, val selected: String?) : Cellar
        data class Open(val name: String) : Cellar
    }

    /** How the bottle stands to the wine case it came in. */
    sealed interface Packing {
        data object Loose : Packing

        /** The bottle stands for its case, set down as it is. */
        data class Whole(val canUnpack: Boolean) : Packing

        /** The case is emptied, bottle after bottle. */
        data object Unpacked : Packing
    }

    val progress: String
        get() = when (count) {
            1 -> L("Bouteille %lld sur %lld", number, total)
            total -> L("%lld bouteilles", count)
            else -> L("Bouteilles %lld à %lld sur %lld", number, number + count - 1, total)
        }
}

sealed interface PlacementAction {
    data class Select(val slot: String) : PlacementAction

    /** Null for the primary cellar. */
    data class Show(val cellarID: String?) : PlacementAction
    data object Unpack : PlacementAction
    data object Repack : PlacementAction
    data object Place : PlacementAction
    data object Later : PlacementAction
    data object Back : PlacementAction
    data object Retry : PlacementAction
    data object Finish : PlacementAction
}

/**
 * One bottle of the batch to place: the bottle in its landscape, the cellar with its free slots, the
 * first one already chosen. "Plus tard" keeps it out of the cellar. A wine case is one step: it goes
 * whole beside the slots, or its bottles take some (`BottlePlacementPage.swift`).
 */
@Composable
fun BottlePlacementPage(content: PlacementContent, onAction: (PlacementAction) -> Unit) {
    val colors = Vinarium.colors
    val bottle = content.bottle
    val hero = remember(bottle.look) { WineDetailContent.Hero.of(bottle.look) }
    BottleScanSheet(
        HERO, { WineHeroScene(hero, HERO, bottleHeight = 150.dp, bottleTop = 56.dp) },
        leading = { if (content.canGoBack) ToolbarIconButton(L("Bouteille précédente"), "chevron.left") { onAction(PlacementAction.Back) } },
        trailing = { ToolbarIconButton(L("Terminer le rangement"), "xmark") { onAction(PlacementAction.Finish) } },
        dock = { Dock(content, onAction) },
    ) {
        Text(content.progress, Modifier.offset(y = (-4).dp), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.wineInk)
        BottleScanTitle(bottle.look.name)
        Text(listOfNotNull(bottle.producer, bottle.details).joinToString(" · "), Modifier.padding(top = 7.dp), style = Vinarium.type.subheadline, color = colors.secondaryLabel, textAlign = TextAlign.Center)
        if (content.cellars.size > 1) CellarMenu(content, onAction)
        Box(Modifier.padding(top = 18.dp).fillMaxWidth()) {
            when (val cellar = content.cellar) {
                PlacementContent.Cellar.Loading -> Box(Modifier.fillMaxWidth().height(180.dp), Alignment.Center) { CircularProgressIndicator(Modifier.size(22.dp), color = colors.secondaryLabel, strokeWidth = 2.5.dp) }
                PlacementContent.Cellar.Failed -> Note(L("Cave indisponible"), L("Les places n'ont pas pu être lues."), "cabinet")
                else -> if (content.packing is PlacementContent.Packing.Whole) WholeCase(content, onAction) else Spot(content, cellar, onAction)
            }
        }
    }
}

@Composable
private fun CellarMenu(content: PlacementContent, onAction: (PlacementAction) -> Unit) {
    val colors = Vinarium.colors
    val shown = content.shownCellar
    var isOpen by remember { mutableStateOf(false) }
    Box(Modifier.padding(top = 17.dp).fillMaxWidth()) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 54.dp).background(colors.secondaryBackground, RoundedCornerShape(17.dp)).plainClickable(!content.isPlacing) { isOpen = true }.padding(horizontal = 16.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            if (shown != null) {
                Icon(Symbol(shown.symbol), null, Modifier.size(22.dp), tint = colors.wineInk)
                Text(shown.displayName, style = Vinarium.type.body.copy(fontWeight = FontWeight.Medium), color = colors.label)
            }
            Spacer(Modifier.weight(1f))
            Icon(Symbol("chevron.down"), null, Modifier.size(20.dp), tint = colors.wineInk)
        }
        MenuEntries(content.cellars.map { cellar -> MenuEntry.Item(cellar.displayName, cellar.symbol, checked = cellar.id == shown?.id) { onAction(PlacementAction.Show(cellar.placementID)) } }, isOpen) { isOpen = false }
    }
}

/** The case set down as it is, whatever the cellar. */
@Composable
private fun WholeCase(content: PlacementContent, onAction: (PlacementAction) -> Unit) {
    val cellar = content.shownCellar?.displayName.orEmpty()
    val cases = content.bottle.cases
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        Note(
            if (cases == 1) L("Caisse de %lld bouteilles", content.count) else L("%lld caisses, %lld bouteilles", cases, content.count),
            if (cases == 1) L("Elle sera posée dans %@, sans emplacement.", cellar) else L("Elles seront posées dans %@, sans emplacement.", cellar),
        ) { WineCrateIcon(Modifier.size(46.dp), Vinarium.colors.wineInk) }
        if ((content.packing as? PlacementContent.Packing.Whole)?.canUnpack == true) PackingLink(L("Choisir des places"), content, Modifier.padding(top = 4.dp)) { onAction(PlacementAction.Unpack) }
    }
}

@Composable
private fun PackingLink(title: String, content: PlacementContent, modifier: Modifier = Modifier, onClick: () -> Unit) =
    WineLink(title, modifier, Vinarium.type.subheadline, enabled = !content.isPlacing, onClick = onClick)

@Composable
private fun Spot(content: PlacementContent, cellar: PlacementContent.Cellar, onAction: (PlacementAction) -> Unit) {
    val isUnpacked = content.packing == PlacementContent.Packing.Unpacked
    when {
        cellar is PlacementContent.Cellar.Open -> Note(L("Sans emplacement"), L("La bouteille sera rangée dans %@.", cellar.name), "bottle.pile")
        cellar is PlacementContent.Cellar.Slots && cellar.free.isEmpty() -> Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
            Note(
                L("Cette cave est pleine"), if (content.cellars.size > 1) L("Une autre cave peut accueillir la bouteille, ou elle attendra hors cave.") else L("La bouteille attendra hors cave."), "cabinet.fill",
            )
            // What is left of the case still stands there without a slot.
            if (isUnpacked) PackingLink(L("Laisser en caisse"), content, Modifier.padding(top = 4.dp)) { onAction(PlacementAction.Repack) }
        }
        cellar is PlacementContent.Cellar.Slots -> Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp)) {
            Row(Modifier.fillMaxWidth().height(24.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                Text(L("Places libres"), Modifier.semantics { heading() }, style = Vinarium.type.headline, color = Vinarium.colors.label)
                if (isUnpacked) PackingLink(L("Laisser en caisse"), content, Modifier.wrapContentHeight(unbounded = true)) { onAction(PlacementAction.Repack) }
            }
            CellarSlotGrid(cellar.slots, cellar.free, cellar.selected) { onAction(PlacementAction.Select(it)) }
        }
    }
}

@Composable
private fun Note(title: String, text: String, symbol: String) = Note(title, text) { Icon(Symbol(symbol), null, Modifier.size(46.dp), tint = Vinarium.colors.wineInk) }

@Composable
private fun Note(title: String, text: String, icon: @Composable () -> Unit) = Column(Modifier.fillMaxWidth().padding(top = 20.dp), Arrangement.spacedBy(9.dp), Alignment.CenterHorizontally) {
    Box(Modifier.padding(bottom = 5.dp)) { icon() }
    Text(title, style = Vinarium.type.headline, color = Vinarium.colors.label, textAlign = TextAlign.Center)
    Text(text, Modifier.widthIn(max = 300.dp), style = Vinarium.type.body, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center)
}

@Composable
private fun Dock(content: PlacementContent, onAction: (PlacementAction) -> Unit) {
    val cellar = content.cellar
    val cases = content.bottle.cases
    val title = when {
        cellar == PlacementContent.Cellar.Loading -> null
        cellar == PlacementContent.Cellar.Failed -> L("Réessayer")
        content.packing is PlacementContent.Packing.Whole -> if (cases == 1) L("Ranger la caisse") else L("Ranger les %lld caisses", cases)
        cellar is PlacementContent.Cellar.Open -> L("Ranger dans %@", cellar.name)
        else -> (cellar as? PlacementContent.Cellar.Slots)?.selected?.let { L("Placer en %@", it.paddedSlot) }
    }
    BottleScanDock(
        title, isWorking = content.isPlacing, link = if (content.isPlaced) L("Garder cette place") else L("Plus tard"), onLink = { onAction(PlacementAction.Later) },
    ) { onAction(if (cellar == PlacementContent.Cellar.Failed) PlacementAction.Retry else PlacementAction.Place) }
}

@Preview
@Composable
private fun BottlePlacementPagePreview() = PreviewSurface { BottlePlacementPage(BottleScanFixtures.placing()) {} }
