package com.polyforms.vinarium.features.wines.components.molecules

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.starRatingInput
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The rating under a wine's name: a tap or a slide sets the stars, a tap on the current one clears them. A favourite's heart goes before. */
@Composable
fun WineHeroRating(rating: Int, isFavorite: Boolean, modifier: Modifier = Modifier, onRate: (Int) -> Unit) {
    var slid by remember { mutableStateOf<Int?>(null) }
    val shown = slid ?: rating
    val colors = Vinarium.colors
    Row(modifier.height(44.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        if (isFavorite) {
            Icon(Symbol("heart.fill"), L("Favori"), Modifier.size(19.dp), tint = if (colors.isDark) Color(0xFFFF5169) else Color(0xFFC92245))
            Box(Modifier.size(1.dp, 16.dp).background(colors.fill))
        }
        Row(Modifier.starRatingInput(rating, onPreview = { slid = it }, onCommit = onRate), Arrangement.spacedBy(4.dp)) {
            for (star in 1..5) Box(Modifier.size(26.dp, 44.dp), contentAlignment = Alignment.Center) {
                Icon(Symbol(if (star <= shown) "star.fill" else "star"), null, Modifier.size(21.dp), tint = if (star <= shown) colors.yellow else colors.secondaryLabel)
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun WineHeroRatingPreview() = PreviewSurface { WineHeroRating(4, true, Modifier.padding(16.dp)) {} }
