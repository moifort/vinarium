package com.polyforms.vinarium.features.dashboard.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.snapping.SnapPosition
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.dashboard.DashboardFixtures
import com.polyforms.vinarium.features.dashboard.DashboardWine
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeSectionHeader
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeWineBackdrop
import com.polyforms.vinarium.features.dashboard.home
import com.polyforms.vinarium.features.wines.tint
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.atoms.PriceTag
import com.polyforms.vinarium.shared.components.atoms.PriceTagContent
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork
import com.polyforms.vinarium.shared.components.organisms.labelText
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/** What the cards of a shelf say: a tasting's day and its rating, or a favourite's domain and its price. */
enum class HomeShelfKind { TASTINGS, FAVORITES }

private const val ASPECT = 0.8f
private val gap = 13.dp

/** Recent tastings and favourites share a shelf, two cards and the start of a third to a screen (`HomeWineList.swift`). */
@Composable
fun HomeWineShelf(title: String, wines: List<DashboardWine>, kind: HomeShelfKind, modifier: Modifier = Modifier, onSeeAll: () -> Unit, onOpen: (String) -> Unit) {
    val state = rememberLazyListState()
    Column(modifier, Arrangement.spacedBy(8.dp)) {
        HomeSectionHeader(title, onTapped = onSeeAll)
        BoxWithConstraints {
            val width = (maxWidth - 40.dp - gap) / 2 * ASPECT * if (LocalDensity.current.fontScale > 1.5f) 1.5f else 1f
            LazyRow(contentPadding = PaddingValues(horizontal = 20.dp), state = state, horizontalArrangement = Arrangement.spacedBy(gap), flingBehavior = rememberSnapFlingBehavior(state, SnapPosition.Start)) {
                items(wines, key = { it.id }) { wine -> HomeWineCard(wine, kind, Modifier.width(width).aspectRatio(ASPECT).plainClickable { onOpen(wine.id) }) }
            }
        }
    }
}

/** One wine: the bottle framed close on its label, tilted, the glass melting away above the name. */
@Composable
private fun HomeWineCard(wine: DashboardWine, kind: HomeShelfKind, modifier: Modifier) = Box(modifier.clip(RoundedCornerShape(16.dp)).semantics(mergeDescendants = true) {}) {
    HomeWineBackdrop(wine.tint, square = true)
    BoxWithConstraints(
        Modifier.fillMaxSize().clearAndSetSemantics {}.graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
            drawContent()
            drawRect(Brush.verticalGradient(0.5f to Color.Black, 0.74f to Color.Transparent), blendMode = BlendMode.DstIn)
        },
    ) {
        val style = remember(wine) { wine.style }
        val label = style.labelCenter
        // Sized on a square card's bottle, turned around its label, which lands on the left, halfway up.
        val height = maxOf(maxWidth, maxHeight / ASPECT * ASPECT) * 1.13f
        val scale = height / 300
        BottleArtwork(
            style, remember(wine) { wine.labelText }, height,
            Modifier.wrapContentSize(Alignment.TopStart, unbounded = true).offset(maxWidth * 0.22f - scale * label.x, maxHeight / 2 - scale * label.y).graphicsLayer {
                transformOrigin = TransformOrigin(label.x / style.canvasWidth, label.y / 300f)
                rotationZ = 12f
            },
            legible = true,
        )
    }
    if (kind == HomeShelfKind.FAVORITES) wine.priceTag?.let { PriceTag(PriceTagContent.Price(it), Modifier.align(Alignment.TopEnd).padding(top = 11.dp)) }
    else if (wine.isFavorite) Icon(Symbol("heart.fill"), L("Favori"), Modifier.align(Alignment.TopEnd).padding(top = 12.dp, end = 11.dp).size(24.dp), tint = Vinarium.colors.red)
    else wine.rating?.let { RatingTag(it, Modifier.align(Alignment.TopEnd).padding(top = 11.dp, end = 10.dp)) }
    val (subtitle, spoken) = if (kind == HomeShelfKind.TASTINGS) wine.tastingSubtitle() to wine.tastingSubtitle(spoken = true) else wine.vintageFirstSubtitle.let { it to it }
    Column(Modifier.align(Alignment.BottomStart).padding(start = 13.dp, end = 8.dp, bottom = 12.dp), Arrangement.spacedBy(3.dp)) {
        Text(
            wine.name, style = Vinarium.type.callout.copy(fontWeight = FontWeight.SemiBold, letterSpacing = (-0.4).sp), color = Vinarium.colors.label, maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        if (subtitle != null) FittedText(
            subtitle, Vinarium.type.footnote.copy(color = Vinarium.colors.label.copy(alpha = 0.8f), letterSpacing = (-0.2).sp),
            Modifier.clearAndSetSemantics { contentDescription = spoken ?: subtitle }, least = 0.8f,
        )
    }
}

@Composable
private fun RatingTag(stars: Int, modifier: Modifier) = Row(
    modifier.background((if (Vinarium.colors.isDark) Color(0xFF141414) else Color.White).copy(alpha = 0.8f), CircleShape).padding(horizontal = 7.dp, vertical = 4.dp)
        .clearAndSetSemantics { contentDescription = L("Note : %lld sur %lld", stars, 5) },
    Arrangement.spacedBy(3.dp), Alignment.CenterVertically,
) {
    Icon(Symbol("star.fill"), null, Modifier.size(15.dp), tint = Vinarium.colors.yellow)
    Text("$stars/5", style = Vinarium.type.footnote.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.label)
}

@Preview(showBackground = true)
@Composable
private fun HomeWineShelfPreview() = PreviewSurface { HomeWineShelf("Mes favoris", DashboardFixtures.home.favorites, HomeShelfKind.FAVORITES, onSeeAll = {}) {} }
