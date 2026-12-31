package com.polyforms.vinarium.features.wines.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.snapping.SnapPosition
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyItemScope
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.outlined.Map
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.dashboard.components.molecules.HomeSectionHeader
import com.polyforms.vinarium.features.search.SearchToolbarButton
import com.polyforms.vinarium.features.wines.Thumbnail
import com.polyforms.vinarium.features.wines.WinesShowcase
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.organisms.AdviceCard
import com.polyforms.vinarium.features.wines.components.organisms.DrinksHeader
import com.polyforms.vinarium.features.wines.components.organisms.GiftsTile
import com.polyforms.vinarium.features.wines.components.organisms.KindCard
import com.polyforms.vinarium.features.wines.components.organisms.MemoryCard
import com.polyforms.vinarium.features.wines.components.organisms.RatingsTile
import com.polyforms.vinarium.features.wines.components.organisms.WineListLinks
import com.polyforms.vinarium.features.wines.components.organisms.landscapeColumns
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.LargeTitlePage
import com.polyforms.vinarium.shared.platform.LoadingState

/** The last tab: figures, tiles and shelves (`WinesPage.swift`). */
@Composable
fun WinesPage(
    showcase: WinesShowcase?,
    portraits: Map<String, Thumbnail>,
    loadFailed: Boolean,
    onRefresh: suspend () -> Unit,
    /** The full list, which every tile, row and card opens unfiltered. */
    onOpenList: () -> Unit,
    onOpenWine: (WinesShowcase.Bottle) -> Unit,
) {
    LargeTitlePage(L("Alcools"), ground = Vinarium.colors.background, trailing = { SearchToolbarButton() }, onRefresh = onRefresh) {
        if (showcase == null) {
            // Nothing from last time and no answer: blank, and a pull tries again.
            if (!loadFailed) item { LoadingState(Modifier.fillParentMaxHeight(0.7f)) }
            return@LargeTitlePage
        }
        item {
            Column(Modifier.padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(13.dp)) {
                DrinksHeader(showcase.figures, showcase.mainDrink)
                if (showcase.gifts.isNotEmpty() || showcase.ratings.isNotEmpty()) Row(horizontalArrangement = Arrangement.spacedBy(13.dp)) {
                    if (showcase.gifts.isNotEmpty()) GiftsTile(showcase.gifts, Modifier.weight(1f), onOpenList)
                    if (showcase.ratings.isNotEmpty()) RatingsTile(showcase.ratings, Modifier.weight(1f), onOpenList)
                }
                WineListLinks(onOpen = onOpenList)
            }
        }
        if (showcase.kinds.isNotEmpty()) item { Shelf(L("Par type"), 8.dp) { items(showcase.kinds) { KindCard(it, onOpenList) } } }
        if (showcase.recommended.isNotEmpty()) item {
            Shelf(L("Conseillés"), onSeeAll = onOpenList) {
                items(showcase.recommended) { advice ->
                    AdviceCard(advice, portraits[advice.bottle.id], shelfWidth(300.dp, showcase.recommended.size == 1)) { onOpenWine(advice.bottle) }
                }
            }
        }
        if (showcase.yearAgo.isNotEmpty()) item {
            Shelf(L("Il y a un an")) {
                items(showcase.yearAgo) { memory -> MemoryCard(memory, shelfWidth(306.dp, showcase.yearAgo.size == 1)) { onOpenWine(memory.bottle) } }
            }
        }
        items(showcase.sections) { section ->
            Shelf(
                when (section.drink) {
                    WinesShowcase.Drink.WINE -> L("Régions")
                    WinesShowcase.Drink.BEER -> L("Bières")
                    WinesShowcase.Drink.SPIRIT -> L("wines.spirits") // not a symbol
                },
            ) { landscapeColumns(section.cards, onOpenList) }
        }
    }
}

@Composable
private fun Shelf(title: String, spacing: Dp = 12.dp, onSeeAll: (() -> Unit)? = null, cards: LazyListScope.() -> Unit) {
    Column(Modifier.padding(top = 30.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        HomeSectionHeader(title, onTapped = onSeeAll)
        val state = rememberLazyListState()
        LazyRow(
            state = state, contentPadding = PaddingValues(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(spacing),
            flingBehavior = rememberSnapFlingBehavior(state, SnapPosition.Start), content = cards,
        )
    }
}

/** A card alone on its shelf takes the page's width. */
private fun LazyItemScope.shelfWidth(width: Dp, alone: Boolean): Modifier = if (alone) Modifier.fillParentMaxWidth() else Modifier.width(width)

@Preview
@Composable
private fun WinesPagePreview() = PreviewSurface { WinesPage(WinesShowcaseFixtures.wine, emptyMap(), false, {}, {}, {}) }
