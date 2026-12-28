package com.polyforms.vinarium.features.scan.bottles.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.DetectedWine
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BOTTLE_COLUMN
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleChecklistRow
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanDock
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanTitle
import com.polyforms.vinarium.features.scan.bottles.components.organisms.DrinkLandscape
import com.polyforms.vinarium.features.scan.bottles.components.organisms.HeroBar
import com.polyforms.vinarium.features.scan.bottles.components.organisms.SHEET_OVERLAP
import com.polyforms.vinarium.features.scan.bottles.components.organisms.scanSheetShape
import com.polyforms.vinarium.features.scan.bottles.scene
import com.polyforms.vinarium.features.scan.bottles.summary
import com.polyforms.vinarium.features.scan.components.pages.rising
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable

private val HERO = 163.dp

sealed interface ChecklistAction {
    data class Count(val id: Int, val count: Int) : ChecklistAction

    /** Drops a line, or takes it back. */
    data class Toggle(val id: Int) : ChecklistAction
    data class Correct(val id: Int) : ChecklistAction
    data object Add : ChecklistAction
    data object Retake : ChecklistAction
    data object Close : ChecklistAction
}

/**
 * What the photo showed, before anything is written: the labels nobody could read gathered at the top,
 * then one line per wine or drink. The button adds every bottle kept (`BottleChecklistPage.swift`).
 */
@Composable
fun BottleChecklistPage(wines: List<DetectedWine>, kept: Set<Int>, maxBottles: Int, onAction: (ChecklistAction) -> Unit) {
    val colors = Vinarium.colors
    val (readable, unreadable) = wines.partition { it.isNamed }
    val keptWines = readable.filter { it.id in kept }
    val list = rememberLazyListState()
    val density = LocalDensity.current
    Column(Modifier.fillMaxSize().background(colors.background)) {
        Box(Modifier.weight(1f)) {
            LazyColumn(Modifier.fillMaxSize(), list) {
                item(key = "head") {
                    Box(Modifier.fillMaxWidth().height(HERO)) { DrinkLandscape(keptWines.map { it.look }.scene()) }
                    Column(
                        Modifier.fillMaxWidth().rising(SHEET_OVERLAP).background(colors.background, scanSheetShape).padding(horizontal = 20.dp).padding(top = 20.dp, bottom = 6.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        BottleScanTitle(L("Vérifier les bouteilles"))
                        Text(wines.summary, Modifier.padding(top = 6.dp), style = Vinarium.type.subheadline, color = colors.secondaryLabel, textAlign = TextAlign.Center)
                        if (unreadable.isNotEmpty()) UnreadableCard(unreadable, isAlone = readable.isEmpty(), Modifier.padding(top = 14.dp)) { onAction(ChecklistAction.Correct(unreadable.first().id)) }
                    }
                }
                items(readable, key = { it.id }) { wine ->
                    Column(Modifier.animateItem()) {
                        BottleChecklistRow(
                            wine, wine.id in kept, maxBottles, onCount = { onAction(ChecklistAction.Count(wine.id, it)) }, onToggle = { onAction(ChecklistAction.Toggle(wine.id)) },
                        ) { onAction(ChecklistAction.Correct(wine.id)) }
                        if (wine.id != readable.last().id) VinariumDivider(Modifier.padding(start = 20.dp + BOTTLE_COLUMN + 10.dp))
                    }
                }
            }
            HeroBar(
                { if (list.firstVisibleItemIndex > 0) Int.MAX_VALUE else list.firstVisibleItemScrollOffset }, with(density) { HERO },
                { ToolbarIconButton(L("Fermer"), "xmark") { onAction(ChecklistAction.Close) } },
            ) { ToolbarIconButton(L("Reprendre la photo"), "camera") { onAction(ChecklistAction.Retake) } }
        }
        // The bottles kept whose number is known.
        val bottles = keptWines.filter { !it.needsCount }.sumOf { it.count }
        val needsCount = keptWines.any { it.needsCount }
        val extra = bottles - maxBottles
        BottleScanDock(
            when {
                bottles > 0 -> L("Ajouter %lld bouteilles", bottles)
                needsCount -> L("Ajouter les bouteilles")
                else -> L("Aucune bouteille sélectionnée")
            },
            warning = when {
                needsCount -> L("Indiquez le nombre de bouteilles de la caisse")
                extra > 0 -> L("%lld bouteilles au plus par ajout : %lld à retirer", maxBottles, extra)
                else -> null
            },
            enabled = bottles > 0 && extra <= 0 && !needsCount,
        ) { onAction(ChecklistAction.Add) }
    }
}

@Composable
private fun UnreadableCard(wines: List<DetectedWine>, isAlone: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val ink = Vinarium.colors.scanWarning
    Row(
        modifier.fillMaxWidth().background(Vinarium.colors.scanWarningGround, RoundedCornerShape(17.dp)).plainClickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 12.dp),
        Arrangement.spacedBy(11.dp), Alignment.CenterVertically,
    ) {
        Icon(Symbol("text.viewfinder"), null, Modifier.size(25.dp), tint = ink)
        Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
            Text(
                if (wines.all { it.cases > 0 }) L("%lld caisses illisibles", wines.sumOf { it.cases }) else L("%lld étiquettes illisibles", wines.size),
                style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = ink,
            )
            Text(if (isAlone) L("Identifier une bouteille") else L("Identifier ou laisser de côté"), style = Vinarium.type.footnote, color = ink)
        }
        Icon(Symbol("chevron.right"), null, Modifier.size(18.dp), tint = ink)
    }
}

@Preview
@Composable
private fun BottleChecklistPagePreview() = PreviewSurface { BottleChecklistPage(BottleScanFixtures.shelf, setOf(0, 1, 2), 60) {} }
