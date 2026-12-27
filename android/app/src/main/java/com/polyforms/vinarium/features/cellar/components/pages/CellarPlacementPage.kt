package com.polyforms.vinarium.features.cellar.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.GridSlot
import com.polyforms.vinarium.features.cellar.MoveGrid
import com.polyforms.vinarium.features.cellar.components.organisms.OpenCellarCard
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.atoms.ActionWorking
import com.polyforms.vinarium.shared.components.atoms.BeverageBadge
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry
import com.polyforms.vinarium.shared.platform.SheetBar
import com.polyforms.vinarium.shared.platform.blocksTouches

/** The bottle to place. */
data class PlacedWine(val id: String, val name: String, val type: BeverageType = BeverageType.WINE, val color: WineColor? = null, val vintage: Int? = null)

/** Where to put a bottle: the free slots of a cellar row by row, or the one button of a cellar without slots (`CellarPlacementPage.swift`). */
@Composable
fun CellarPlacementPage(
    wine: PlacedWine,
    /** The free slots, null for a cellar that has none to offer. */
    rows: List<MoveGrid.Row>,
    /** The household's cellars; a menu shows once there are two. */
    cellars: List<CellarSummary>, cellar: CellarSummary?, suggestion: String?, isPlacing: Boolean,
    onCancel: () -> Unit, onSelect: (String) -> Unit, onPlace: (GridSlot?) -> Unit,
) = Box(Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground)) {
    var chosen by remember { mutableStateOf<GridSlot?>(null) }
    Column(Modifier.navigationBarsPadding()) {
        SheetBar(L("Placement"), leading = { ToolbarIconButton(L("Annuler"), "xmark", enabled = !isPlacing, onClick = onCancel) })
        Row(Modifier.fillMaxWidth().background(Vinarium.colors.tertiaryFill).padding(16.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            BeverageBadge(wine.type, wine.color)
            Column {
                Text(wine.name, style = Vinarium.type.headline, color = Vinarium.colors.label)
                wine.vintage?.let { Text("$it", style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel) }
            }
        }
        if (cellars.size > 1) {
            CellarMenu(cellars, cellar, Modifier.blocksTouches(isPlacing), onSelect)
            VinariumDivider()
        }
        if (cellar?.isOpen == true) ActionWorking(isPlacing) { OpenCellarCard(cellar.displayName, Modifier.padding(20.dp).blocksTouches(isPlacing)) { onPlace(null) } }
        else LazyColumn(contentPadding = PaddingValues(vertical = 16.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
            items(rows, key = { it.row }) { row ->
                Column(Modifier.padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp)) {
                    Row(Modifier.padding(start = 16.dp).semantics(mergeDescendants = true) { heading() }, Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
                        Icon(Symbol("cabinet"), null, Modifier.size(18.dp), tint = Vinarium.colors.secondaryLabel)
                        Text(L("Rangée %@", row.label), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.secondaryLabel)
                    }
                    Column(Modifier.clip(RoundedCornerShape(26.dp)).background(Vinarium.colors.secondaryGroupedBackground)) {
                        for (slot in row.slots) {
                            val position = "${slot.rowLabel}${slot.colLabel}"
                            FormRow(divider = slot != row.slots.last(), onClick = { chosen = slot }) {
                                Text(position, Modifier.weight(1f), style = Vinarium.type.body.copy(fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Medium), color = Vinarium.colors.label)
                                if (position == suggestion) Text(L("Suggéré"), Modifier.background(Vinarium.colors.blue, CircleShape).padding(horizontal = 8.dp, vertical = 3.dp), style = Vinarium.type.caption, color = Color.White)
                            }
                        }
                    }
                }
            }
        }
    }
    // Nothing closes in the middle of the write.
    if (isPlacing && cellar?.isOpen != true) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.1f)).blocksTouches(true), Alignment.Center) {
        CircularProgressIndicator(Modifier.size(24.dp), color = Vinarium.colors.secondaryLabel, strokeWidth = 2.5.dp)
    }
    chosen?.let { slot ->
        AlertDialog(
            { chosen = null },
            confirmButton = { TextButton({ chosen = null; onPlace(slot) }) { Text(L("Confirmer")) } }, dismissButton = { TextButton({ chosen = null }) { Text(L("Annuler")) } },
            title = { Text(L("Placer en %@ ?", "${slot.rowLabel}${slot.colLabel}"), style = Vinarium.type.title3) },
        )
    }
}

/** Which cellar is shown, for a household that has several. */
@Composable
private fun CellarMenu(cellars: List<CellarSummary>, cellar: CellarSummary?, modifier: Modifier, onSelect: (String) -> Unit) = Row(modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
    var isOpen by remember { mutableStateOf(false) }
    Icon(Symbol("cabinet"), null, Modifier.size(20.dp), tint = Vinarium.colors.secondaryLabel)
    Text(L("Cave"), Modifier.weight(1f), style = Vinarium.type.body, color = Vinarium.colors.secondaryLabel)
    Box {
        Row(Modifier.heightIn(min = 44.dp).plainClickable { isOpen = true }, Arrangement.spacedBy(4.dp), Alignment.CenterVertically) {
            Text(cellar?.displayName.orEmpty(), style = Vinarium.type.body, color = Vinarium.colors.accent)
            Icon(Symbol("chevron.up.chevron.down"), null, Modifier.size(18.dp), tint = Vinarium.colors.accent)
        }
        MenuEntries(cellars.map { MenuEntry.Item(it.displayName, null, checked = it.id == cellar?.id) { onSelect(it.id) } }, isOpen) { isOpen = false }
    }
}

@Preview
@Composable
private fun CellarPlacementPagePreview() = PreviewSurface {
    val grid = CellarFixtures.moveGrid("bas")
    CellarPlacementPage(PlacedWine("1", "Pavillon Rouge", color = WineColor.RED, vintage = 2015), grid.shownRows(freeOnly = true), grid.cellars, grid.cellar, "A3", false, {}, {}) {}
}
