package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.WineGroup
import com.polyforms.vinarium.features.wines.WineListFilters
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.molecules.WineListRow
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider

/** The wines of a list under their headings, each group on one card. */
fun LazyListScope.wineGroups(groups: List<WineGroup>, onPrefetch: (String) -> Unit = {}, onWine: (Wine) -> Unit) {
    for (group in groups) {
        item(key = "group-${group.label}") {
            Text(
                group.label, Modifier.padding(horizontal = 36.dp).padding(top = 18.dp, bottom = 9.dp).semantics { heading() },
                style = Vinarium.type.headline, color = Vinarium.colors.secondaryLabel,
            )
        }
        itemsIndexed(group.wines, key = { _, wine -> wine.id }) { index, wine ->
            LaunchedEffect(wine.id) { onPrefetch(wine.id) }
            val (top, bottom) = (if (index == 0) 26.dp else 0.dp) to (if (index == group.wines.lastIndex) 26.dp else 0.dp)
            Column(
                Modifier.animateItem().padding(horizontal = 16.dp).clip(RoundedCornerShape(top, top, bottom, bottom)).background(Vinarium.colors.secondaryGroupedBackground)
                    .clickable { onWine(wine) },
            ) {
                WineListRow(wine, Modifier.padding(horizontal = 20.dp, vertical = 14.dp))
                if (index < group.wines.lastIndex) VinariumDivider(Modifier.padding(start = 42.dp, end = 20.dp))
            }
        }
    }
}

@Preview
@Composable
private fun WineGroupsPreview() = PreviewSurface { LazyColumn { wineGroups(WineGroup.of(WinesShowcaseFixtures.list, WineListFilters())) {} } }
