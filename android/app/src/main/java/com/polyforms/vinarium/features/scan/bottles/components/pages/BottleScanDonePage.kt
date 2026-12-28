package com.polyforms.vinarium.features.scan.bottles.components.pages

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.CellarCountTag
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.PlacedBatch
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BOTTLE_COLUMN
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanDock
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanSheet
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanTitle
import com.polyforms.vinarium.features.scan.bottles.components.organisms.DrinkLandscape
import com.polyforms.vinarium.features.scan.bottles.components.organisms.ScannedBottle
import com.polyforms.vinarium.features.scan.bottles.components.organisms.ScannedBottleStack
import com.polyforms.vinarium.features.scan.bottles.scene
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CaseTag
import com.polyforms.vinarium.shared.components.atoms.CellarTag
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider

private val HERO = 220.dp

/** The end of the flow: how many bottles went in, how many stand in a cellar and how many wait outside, then where each wine's bottles are. */
@Composable
fun BottleScanDonePage(wines: List<PlacedBatch>, onDone: () -> Unit) {
    val total = wines.sumOf { it.bottles }
    val placed = wines.sumOf { it.placements.size }
    // The cellars are named once the bottles went to more than one.
    val namesCellars = wines.flatMap { it.placements }.map { it.cellarName }.distinct().size > 1
    val looks = wines.map { it.look }
    BottleScanSheet(
        HERO,
        {
            DrinkLandscape(looks.scene())
            ScannedBottleStack(looks, 117.dp, Modifier.align(Alignment.BottomCenter).padding(bottom = 44.dp))
        },
        dock = { BottleScanDock(L("Terminé"), onClick = onDone) },
    ) {
        BottleScanTitle(L("%lld bouteilles ajoutées", total))
        Text(
            listOfNotNull(if (placed > 0) L("%lld en cave", placed) else null, if (total > placed) L("%lld hors cave", total - placed) else null).joinToString(" · "),
            Modifier.padding(top = 7.dp), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center,
        )
        Column(Modifier.padding(top = 11.dp).fillMaxWidth()) {
            for (wine in wines) {
                Line(wine, namesCellars)
                if (wine != wines.last()) VinariumDivider(Modifier.padding(start = BOTTLE_COLUMN + 10.dp))
            }
        }
    }
}

/** One wine of the batch with where each of its bottles went. */
@Composable
private fun Line(wine: PlacedBatch, namesCellars: Boolean) = Row(
    Modifier.fillMaxWidth().heightIn(min = 88.dp).padding(vertical = 9.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
) {
    val colors = Vinarium.colors
    Box(Modifier.width(BOTTLE_COLUMN), Alignment.Center) { ScannedBottle(wine.look, 70.dp, maxWidth = 50.dp) }
    Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
        wine.producer?.let { Text(it, style = Vinarium.type.footnote, color = colors.secondaryLabel) }
        Text(wine.look.name, style = Vinarium.type.headline, color = colors.label)
        for (group in wine.groups) FlowRow(Modifier.padding(top = 3.dp), Arrangement.spacedBy(5.dp), Arrangement.spacedBy(5.dp)) {
            if (group.slots.isEmpty() || group.isCase) {
                CellarTag(group.cellarName)
                if (group.isCase) CaseTag(wine.cases, group.count) else if (group.count > 1) CellarCountTag(group.count)
            } else {
                if (namesCellars) CellarTag(group.cellarName)
                for (slot in group.slots) SlotTag(BottlePlace.Slot(slot))
            }
        }
        if (wine.outside > 0) {
            val spoken = L("%lld hors cave", wine.outside)
            Row(Modifier.padding(top = 3.dp).heightIn(min = 20.dp).clearAndSetSemantics { contentDescription = spoken }, Arrangement.spacedBy(5.dp), Alignment.CenterVertically) {
                Text(L("Hors cave"), style = Vinarium.type.footnote, color = colors.secondaryLabel)
                if (wine.outside > 1) CellarCountTag(wine.outside)
            }
        }
    }
}

@Preview
@Composable
private fun BottleScanDonePagePreview() = PreviewSurface { BottleScanDonePage(BottleScanFixtures.placed) {} }
