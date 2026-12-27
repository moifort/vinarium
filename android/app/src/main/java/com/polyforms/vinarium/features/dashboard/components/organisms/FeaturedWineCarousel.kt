package com.polyforms.vinarium.features.dashboard.components.organisms

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.dashboard.DashboardFixtures
import com.polyforms.vinarium.features.dashboard.DashboardWine
import com.polyforms.vinarium.features.dashboard.home
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.Fonts
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CellarSlotMap
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.atoms.OutlinedTag
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.organisms.BottleArtwork
import com.polyforms.vinarium.shared.components.organisms.VineyardLayout
import com.polyforms.vinarium.shared.components.organisms.VineyardPhoto
import com.polyforms.vinarium.shared.components.organisms.VineyardPlaces
import com.polyforms.vinarium.shared.components.organisms.labelText
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import kotlinx.coroutines.launch

private object Hero {
    val card = 258.dp
    val actionsLift = 11.dp
    val actions = 49.dp
    val dotsLift = 10.dp
    val dots = 35.dp
    val dotsFoot = 8.dp

    /** The section under the card's top, down to its edge. */
    val belowCardTop = card + actionsLift + actions + dotsLift + dots + dotsFoot

    /** Where the photograph's own sky starts above the card. */
    val paintingAbove = 133.dp
    val painting = paintingAbove + belowCardTop + VineyardPlaces.HOME_LEAD.dp
}

/**
 * The wines ready to open, a page each across the whole width: the bottle standing in a photograph of
 * its vineyards, the wine's name large in a serif, where it stands in the cellar and its state in an
 * outlined tag (`FeaturedWineCarousel.swift`). The landscape is the whole top of the home: its sky runs
 * unbroken from the top of the screen, under [heading], down to the section's edge.
 */
@Composable
fun FeaturedWineCarousel(
    wines: List<DashboardWine>, modifier: Modifier = Modifier, onOpen: (String) -> Unit, onFavorite: (DashboardWine) -> Unit,
    /** What stands over the first wine's sky, above the cards. */
    heading: @Composable () -> Unit,
) = Box(modifier.fillMaxWidth()) {
    val pager = rememberPagerState { wines.size }
    val scope = rememberCoroutineScope()
    HorizontalPager(pager, Modifier.matchParentSize(), beyondViewportPageCount = 1, key = { wines[it].id }) { index ->
        val wine = wines[index]
        Box(Modifier.fillMaxSize()) {
            Landscape(wine, Modifier.fillMaxSize())
            Column(Modifier.align(Alignment.BottomCenter).padding(bottom = Hero.dotsLift + Hero.dots + Hero.dotsFoot), horizontalAlignment = Alignment.CenterHorizontally) {
                FeaturedWineCard(wine) { onOpen(wine.id) }
                Row(Modifier.padding(top = Hero.actionsLift).height(Hero.actions), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                    OpenButton { onOpen(wine.id) }
                    FavoriteButton(wine.isFavorite) { onFavorite(wine) }
                }
            }
        }
    }
    // Above the pager, and out of its way where nothing is drawn.
    Column {
        heading()
        Spacer(Modifier.height(Hero.belowCardTop - Hero.dots - Hero.dotsFoot))
        Box(Modifier.fillMaxWidth().height(Hero.dots), Alignment.Center) {
            if (wines.size > 1) Dots(wines, pager.targetPage) { scope.launch { pager.animateScrollToPage(it, animationSpec = Motion.smooth()) } }
        }
        Spacer(Modifier.height(Hero.dotsFoot))
    }
}

/** A solid white capsule marks the selected wine among the translucent dots. */
@Composable
private fun Dots(wines: List<DashboardWine>, selected: Int, onSelect: (Int) -> Unit) = Row {
    wines.forEachIndexed { index, wine ->
        val isSelected = index == selected
        val width by animateDpAsState(if (isSelected) 24.dp else 7.dp, Motion.spring(0.24), label = "dot")
        Box(
            Modifier.plainClickable(role = Role.Tab) { onSelect(index) }.height(Hero.dots).padding(horizontal = 5.dp).semantics {
                contentDescription = wine.name
                this.selected = isSelected
            },
            Alignment.Center,
        ) { Box(Modifier.size(width, 7.dp).background(Color.White.copy(alpha = if (isSelected) 1f else 0.44f), CircleShape)) }
    }
}

/** The photograph from the section's edge up, its sky carried on above it with the colour it has at its top. */
@Composable
private fun Landscape(wine: DashboardWine, modifier: Modifier) {
    val photo = remember(wine) { wine.photo }
    val sky = photo?.let { VineyardPlaces.skyAbove(it, Vinarium.colors.isDark) } ?: Color(0xFFA3C2E5)
    Box(modifier.clipToBounds().background(sky)) {
        VineyardPhoto(photo, VineyardLayout.Home(wine.beverageType, wine.subtype), Modifier.fillMaxSize().wrapContentHeight(Alignment.Bottom, unbounded = true).height(Hero.painting))
    }
}

/** The white pill that opens the wine. */
@Composable
private fun OpenButton(onOpen: () -> Unit) = Box(
    Modifier.shadow(3.dp, CircleShape, spotColor = Color.Black.copy(alpha = 0.3f)).clip(CircleShape).background(Color(0xFFFAFAFA))
        .clickable(role = Role.Button, onClick = onOpen).widthIn(min = 169.dp).height(Hero.actions).padding(horizontal = 18.dp),
    Alignment.Center,
) { Text(L("Voir la fiche"), fontSize = 17.sp, lineHeight = 22.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.42).sp, color = Color(0xFF121014), maxLines = 1) }

/** A round glass button: an empty heart until the wine is a favourite. Either way a confirmation asks first. */
@Composable
private fun FavoriteButton(isFavorite: Boolean, onTap: () -> Unit) = Box(
    Modifier.size(Hero.actions).clip(CircleShape).background(Color(0x663A3A3E)).background(Brush.linearGradient(listOf(Color.White.copy(alpha = 0.2f), Color.White.copy(alpha = 0.12f))))
        .border(0.8.dp, Color.White.copy(alpha = 0.22f), CircleShape).clickable(role = Role.Button, onClick = onTap),
    Alignment.Center,
) {
    Crossfade(isFavorite, label = "heart") { full ->
        Icon(Symbol(if (full) "heart.fill" else "heart"), if (full) L("Retirer des favoris") else L("Ajouter aux favoris"), Modifier.size(27.dp), tint = Color.White)
    }
}

/** The card of a page, over its landscape. */
@Composable
private fun FeaturedWineCard(wine: DashboardWine, onTap: () -> Unit) {
    val isDark = Vinarium.colors.isDark
    // Dark words over the day, white ones over the dusk.
    val ink = if (isDark) Color.White else Color(0xFF421B2A)
    val style = remember(wine) { wine.style }
    Box(Modifier.fillMaxWidth().height(Hero.card).plainClickable(onClick = onTap).semantics(mergeDescendants = true) {}.padding(horizontal = 4.dp)) {
        Box(Modifier.align(Alignment.TopEnd).padding(top = 18.dp, end = 28.dp).width(80.dp), Alignment.BottomCenter) {
            // Where the bottle stands on the ground.
            Box(Modifier.size(48.dp, 8.dp).blur(3.dp, BlurredEdgeTreatment.Unbounded).background(Color(0xBA170D1D), CircleShape))
            BottleArtwork(style, remember(wine) { wine.labelText }, 240.dp, Modifier.wrapContentWidth(unbounded = true))
        }
        // The bottle's axis stays 68 points from the edge even on a wide decanter; the words run up to it.
        val room = maxOf(108f, 68 + style.outline.width() * 0.4f + 8)
        Column(Modifier.fillMaxWidth().padding(start = 23.dp, end = room.dp, top = 5.dp)) {
            val shade = if (isDark) TextStyle(shadow = Shadow(Color(0x63241531), Offset(0f, 3f), 7f)) else TextStyle.Default
            Name(wine.name, shade.copy(color = ink))
            wine.subtitle?.let {
                Text(
                    it, Modifier.padding(top = 8.dp), style = shade.copy(ink, 15.sp, FontWeight.Medium, letterSpacing = (-0.3).sp, lineHeight = 18.sp), maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Row(Modifier.padding(top = 7.dp).height(42.dp), verticalAlignment = Alignment.CenterVertically) {
                val words = shade.copy(ink, 15.sp, FontWeight.Medium, letterSpacing = (-0.24).sp, lineHeight = 18.sp)
                if (wine.hasSlot) SlotPlace(wine, words) else OpenPlace(wine, words)
            }
            OutlinedTag(wine.stateText, if (isDark) Color.White else Color(0xFF692037), Modifier.padding(top = 11.dp))
        }
    }
}

/** A long name starts a size smaller, then shrinks to hold on one line down to 32 before it wraps. */
@Composable
private fun Name(name: String, style: TextStyle) = BoxWithConstraints {
    val full = if (name.length >= 14) 36f else 39f
    val base = style.copy(fontWeight = FontWeight.Medium, fontFamily = Fonts.serif, letterSpacing = (-1.55).sp)
    val measurer = rememberTextMeasurer()
    val room = constraints.maxWidth
    val size = remember(name, room) {
        generateSequence(full) { it - 0.5f }.takeWhile { it >= 32f }.firstOrNull { measurer.measure(name, base.copy(fontSize = it.sp), softWrap = false).size.width <= room }
    }
    if (size != null) Text(name, style = base.copy(fontSize = size.sp, lineHeight = (size * 1.2f).sp), maxLines = 1, softWrap = false)
    else BasicText(
        name, style = base.copy(fontSize = 32.sp, lineHeight = 1.15.em), maxLines = 3, overflow = TextOverflow.Ellipsis,
        autoSize = TextAutoSize.StepBased(25.6.sp, 32.sp, 0.5.sp),
    )
}

/** Where the bottle stands: its slot lit on a small plan, the slot, how many wait there, and the cellar. */
@Composable
private fun SlotPlace(wine: DashboardWine, words: TextStyle) = Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
    val (rows, cols) = (wine.cellarRows ?: 0) to (wine.cellarCols ?: 0)
    wine.slot?.takeIf { rows > 0 && cols > 0 }?.let { (row, col) -> CellarSlotMap(rows, cols, row, col, words.color, 42.dp) }
    Column(Modifier.fillMaxHeight(), Arrangement.SpaceBetween) {
        Row(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) {
            SlotTag(BottlePlace.Slot(wine.position.orEmpty()), ink = words.color)
            if ((wine.stock ?: 0) > 1) {
                Text("·", Modifier.clearAndSetSemantics {}, style = words)
                FittedText(L("%lld bouteilles", wine.stock), words, least = 0.8f)
            }
        }
        FittedText(wine.cellarDisplayName ?: L("Cave"), words, Modifier.offset(y = 2.dp), least = 0.8f)
    }
}

/** A cellar without slots: its icon, its name, and how many when there are several. */
@Composable
private fun OpenPlace(wine: DashboardWine, words: TextStyle) = Row(horizontalArrangement = Arrangement.spacedBy(9.dp), verticalAlignment = Alignment.CenterVertically) {
    Icon(Symbol("bottle.pile"), null, Modifier.size(28.dp), tint = words.color)
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        FittedText(wine.cellarDisplayName ?: L("Cave"), words, least = 0.8f)
        if ((wine.stock ?: 0) > 1) FittedText(L("%lld bouteilles", wine.stock), words, least = 0.8f)
    }
}

@Preview
@Composable
private fun FeaturedWineCarouselPreview() = PreviewSurface { FeaturedWineCarousel(DashboardFixtures.home.featured, onOpen = {}, onFavorite = {}) { Spacer(Modifier.height(40.dp)) } }
