package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.components.atoms.BeverageBadge
import com.polyforms.vinarium.shared.components.atoms.StarRatingView
import com.polyforms.vinarium.shared.components.molecules.MemberTagLine
import com.polyforms.vinarium.shared.components.molecules.WineRowHeading
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

@Composable
fun WineListRow(wine: Wine, modifier: Modifier = Modifier) {
    val colors = Vinarium.colors
    val (domain, subtitle) = wine.listDomain to wine.listSubtitle
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        // Level with the first line, whatever stands on it.
        Box(Modifier.height(if (domain == null) 22.dp else 17.dp), contentAlignment = Alignment.Center) { BeverageBadge(wine.beverageType, wine.color) }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            WineRowHeading(domain, { Text(wine.name, style = Vinarium.type.headline, color = colors.label) }) {
                wine.rating?.let { StarRatingView(it, size = 17.dp) }
                if (wine.isInCellar) Icon(Symbol("cabinet"), L("En cave"), Modifier.size(15.dp), tint = colors.secondaryLabel)
                if (wine.isFavorite) Icon(Symbol("heart.fill"), L("Favori"), Modifier.size(20.dp), tint = colors.red)
            }
            if (subtitle != null || wine.ownerName != null) MemberTagLine(wine.ownerName) {
                if (subtitle != null) Text(subtitle, style = Vinarium.type.subheadline, color = colors.secondaryLabel)
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun WineListRowPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) { WinesShowcaseFixtures.list.forEach { WineListRow(it) } }
}
