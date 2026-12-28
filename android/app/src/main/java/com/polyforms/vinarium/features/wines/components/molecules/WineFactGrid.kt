package com.polyforms.vinarium.features.wines.components.molecules

import android.content.ClipData
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalClipboard
import androidx.compose.ui.platform.toClipEntry
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.features.wines.WineFact
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry
import kotlinx.coroutines.launch

/**
 * What a wine is, as one grid of tiles with a hairline between them: a small caption over each value.
 * Only the facts given are drawn; a long press copies a value. On a page where they can be corrected,
 * each tile is a button and a fact still unknown keeps its tile, asking to be filled in.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun WineFactGrid(facts: List<WineFact>, modifier: Modifier = Modifier, /** Null where the grid is only read. */ onEdit: ((WineFact) -> Unit)? = null) {
    val colors = Vinarium.colors
    val shape = RoundedCornerShape(14.dp)
    val hairline = 0.5.dp
    Column(modifier.fillMaxWidth().clip(shape).background(colors.secondaryBackground).border(hairline, colors.separator, shape)) {
        remember(facts) { WineFact.rows(facts) }.forEachIndexed { index, row ->
            if (index > 0) Box(Modifier.fillMaxWidth().height(hairline).background(colors.separator))
            Row(Modifier.height(IntrinsicSize.Min)) {
                row.forEachIndexed { column, fact ->
                    if (column > 0) Box(Modifier.width(hairline).fillMaxHeight().background(colors.separator))
                    key(fact.id) { Tile(fact, Modifier.weight(1f).fillMaxHeight(), onEdit) }
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun Tile(fact: WineFact, modifier: Modifier, onEdit: ((WineFact) -> Unit)?) {
    val clipboard = LocalClipboard.current
    val scope = rememberCoroutineScope()
    var showsMenu by remember { mutableStateOf(false) }
    Box(
        modifier.combinedClickable(null, null, onLongClick = { if (fact.value != null) showsMenu = true }, onLongClickLabel = L("Copier")) { onEdit?.invoke(fact) }
            .padding(horizontal = 14.dp, vertical = 12.dp),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
            FittedText(fact.title.uppercase(), Vinarium.type.footnote.copy(letterSpacing = 0.3.sp, color = Vinarium.colors.secondaryLabel), least = 0.7f)
            if (fact.value != null) {
                Text(
                    fact.value, if (fact.spoken == null) Modifier else Modifier.semantics { contentDescription = fact.spoken },
                    style = Vinarium.type.headline, color = Vinarium.colors.label,
                )
            } else Text(L("Ajouter"), style = Vinarium.type.body, color = Vinarium.colors.wineInk)
        }
        MenuEntries(listOf(MenuEntry.Item(L("Copier"), "doc.on.doc") { scope.launch { clipboard.setClipEntry(ClipData.newPlainText(fact.title, fact.value).toClipEntry()) } }), showsMenu) { showsMenu = false }
    }
}

@Preview(showBackground = true)
@Composable
private fun WineFactGridPreview() = PreviewSurface { WineFactGrid(WineDetailFixtures.complete.facts, Modifier.padding(16.dp)) }
