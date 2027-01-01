package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeWineBackdrop
import com.polyforms.vinarium.features.wines.WinesShowcase
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.molecules.LandscapeFill
import com.polyforms.vinarium.features.wines.components.molecules.LandscapeFraming
import com.polyforms.vinarium.features.wines.components.molecules.TiltedBottle
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.bottle.BeverageArtwork
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.vineyard.VineyardAtlas

/** The four figures of the page in the sky of the main drink's landscape. */
@Composable
fun DrinksHeader(figures: WinesShowcase.Figures, mainDrink: WinesShowcase.Drink, modifier: Modifier = Modifier) {
    val landscape = when (mainDrink) {
        WinesShowcase.Drink.WINE -> VineyardAtlas.shipped?.entries?.firstOrNull { it.id == "fr-nuits" }?.photo
        WinesShowcase.Drink.BEER -> BeverageArtwork.Landscape("header-beer.webp", "#9FB2C9", "#8A5A1E")
        WinesShowcase.Drink.SPIRIT -> BeverageArtwork.Landscape("header-spirit.webp", "#A9B4C9", "#4A3A22")
    }
    Box(modifier.fillMaxWidth().height(160.dp).clip(RoundedCornerShape(24.dp))) {
        LandscapeFill(landscape, framing = LandscapeFraming(anchorY = if (mainDrink == WinesShowcase.Drink.WINE) 0.48f else 0.77f))
        Row(Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(top = 13.dp), horizontalArrangement = Arrangement.SpaceBetween) {
            Figure(figures.drinks, L("Alcools"))
            Figure(figures.tastings, L("Dégustations"))
            Figure(figures.countries, L("wines.countries")) // not a symbol
            Figure(figures.favorites, L("Favoris"))
        }
    }
}

@Composable
private fun Figure(value: Int, title: String) {
    // Always over a light sky.
    val ink = Color(0xFF1D1B1C)
    Column(Modifier.semantics(mergeDescendants = true) {}) {
        Text("%,d".format(value), fontSize = 26.sp, lineHeight = 31.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.8).sp, color = ink, maxLines = 1)
        Text(title, fontSize = 13.sp, lineHeight = 16.sp, fontWeight = FontWeight.Medium, letterSpacing = (-0.1).sp, color = ink, maxLines = 1)
    }
}

/** The last two bottles received: the latest large in front, the one before it smaller behind. */
@Composable
fun GiftsTile(bottles: List<WinesShowcase.Bottle>, modifier: Modifier = Modifier, onTapped: () -> Unit) {
    WineTile(L("Cadeaux"), modifier, onTapped) {
        bottles.firstOrNull()?.let { HomeWineBackdrop(it.tint, square = true) }
        BoxWithConstraints(
            Modifier.fillMaxSize().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
                drawContent()
                drawRect(Brush.verticalGradient(0.58f to Color.Black, 0.81f to Color.Transparent), blendMode = BlendMode.DstIn)
            },
        ) {
            // Drawn for a tile 170 points wide, centred in a wider one.
            val left = maxWidth / 2 - 85.dp
            // Beers and spirits are wider for their height: drawn shorter, the labels match.
            fun height(bottle: WinesShowcase.Bottle) = if (bottle.beverageType == BeverageType.WINE) 350.dp else 316.dp
            if (bottles.size > 1) {
                TiltedBottle(bottles[1], height(bottles[1]) * 0.84f, left + 133.dp, 54.dp, 16f)
                TiltedBottle(bottles[0], height(bottles[0]) * 1.22f, left + 61.dp, 68.dp, 8f)
            } else {
                bottles.firstOrNull()?.let { TiltedBottle(it, height(it) * 1.18f, left + 85.dp, 66.dp, 12f) }
            }
        }
    }
}

/** How the drinks rated spread over the stars. */
@Composable
fun RatingsTile(levels: List<WinesShowcase.RatingLevel>, modifier: Modifier = Modifier, onTapped: () -> Unit) {
    val colors = Vinarium.colors
    WineTile(L("Notés"), modifier.background(colors.secondaryBackground, RoundedCornerShape(24.dp)), onTapped) {
        val most = levels.maxOfOrNull { it.count } ?: 1
        Column(
            Modifier.fillMaxSize().padding(horizontal = 15.dp).padding(top = 17.dp).clearAndSetSemantics {},
            verticalArrangement = Arrangement.spacedBy(if (levels.size > 3) 6.dp else 14.dp),
        ) {
            for (level in levels) Row(Modifier.height(15.dp), horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) {
                Row(Modifier.width(28.dp), horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("${level.stars}", fontSize = 13.sp, lineHeight = 15.sp, fontWeight = FontWeight.SemiBold, color = colors.label)
                    Icon(Symbol("star.fill"), null, Modifier.size(14.dp), tint = colors.yellow)
                }
                Box(Modifier.weight(1f)) {
                    Box(Modifier.fillMaxWidth(level.count.toFloat() / most).widthIn(min = 10.dp).height(10.dp).background(colors.yellow, CircleShape))
                }
            }
        }
    }
}

@Composable
private fun WineTile(title: String, modifier: Modifier, onTapped: () -> Unit, content: @Composable BoxScope.() -> Unit) {
    Box(modifier.fillMaxWidth().height(170.dp).clip(RoundedCornerShape(24.dp)).plainClickable(onClick = onTapped)) {
        content()
        Text(
            title, Modifier.align(Alignment.BottomStart).padding(start = 15.dp, bottom = 13.dp),
            fontSize = 20.sp, lineHeight = 24.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.5).sp, color = Vinarium.colors.label, maxLines = 1,
        )
    }
}

/** The three lists, one under the other. */
@Composable
fun WineListLinks(modifier: Modifier = Modifier, onOpen: () -> Unit) {
    Column(modifier.clip(RoundedCornerShape(20.dp)).background(Vinarium.colors.secondaryBackground)) {
        ListLink(L("Tout"), "tab.drinks.fill", onOpen)
        VinariumDivider(Modifier.padding(start = 54.dp))
        ListLink(L("Mes préférés"), "heart.fill", onOpen)
        VinariumDivider(Modifier.padding(start = 54.dp))
        ListLink(L("Liste d’envies"), "bookmark.fill", onOpen)
    }
}

@Composable
private fun ListLink(title: String, symbol: String, onOpen: () -> Unit) {
    val colors = Vinarium.colors
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp).plainClickable(onClick = onOpen).padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(13.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.width(26.dp), contentAlignment = Alignment.Center) { Icon(Symbol(symbol), null, Modifier.size(23.dp), tint = colors.label) }
        Text(title, Modifier.weight(1f), style = Vinarium.type.body.copy(fontWeight = FontWeight.Medium), color = colors.label)
        Icon(Symbol("chevron.right"), null, Modifier.size(20.dp), tint = colors.tertiaryLabel)
    }
}

@Preview(showBackground = true)
@Composable
private fun WineTilesPreview() = PreviewSurface {
    val showcase = WinesShowcaseFixtures.wine
    Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(13.dp)) {
        DrinksHeader(showcase.figures, showcase.mainDrink)
        Row(horizontalArrangement = Arrangement.spacedBy(13.dp)) {
            GiftsTile(showcase.gifts, Modifier.weight(1f)) {}
            RatingsTile(showcase.ratings, Modifier.weight(1f)) {}
        }
        WineListLinks {}
    }
}
