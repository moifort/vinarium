package com.polyforms.vinarium.features.scan.bottles.components.organisms

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.components.pages.rising
import com.polyforms.vinarium.features.wines.WineDetail
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.shared.Fonts
import com.polyforms.vinarium.shared.components.atoms.ActionWorking
import com.polyforms.vinarium.shared.components.atoms.WorkingLabel
import com.polyforms.vinarium.shared.components.organisms.VineyardLayout
import com.polyforms.vinarium.shared.components.organisms.VineyardPhoto
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.ScreenBar

/** How far the sheet goes up over the landscape. */
internal val SHEET_OVERLAP = 34.dp
internal val scanSheetShape = RoundedCornerShape(topStart = 33.dp, topEnd = 33.dp)

/**
 * The shape shared by the pages of the flow: a landscape under the bar, then a sheet that overlaps it
 * and scrolls with it, and what the page offers next at its foot (`BottleScanSheet.swift`).
 */
@Composable
fun BottleScanSheet(
    heroHeight: Dp,
    hero: @Composable BoxScope.() -> Unit,
    leading: @Composable () -> Unit = {},
    trailing: @Composable RowScope.() -> Unit = {},
    dock: @Composable () -> Unit = {},
    content: @Composable ColumnScope.() -> Unit,
) {
    val colors = Vinarium.colors
    val scroll = rememberScrollState()
    Column(Modifier.fillMaxSize().background(colors.background).imePadding()) {
        Box(Modifier.weight(1f)) {
            Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
                Box(Modifier.fillMaxWidth().height(heroHeight), content = hero)
                Column(
                    Modifier.fillMaxWidth().rising(SHEET_OVERLAP).background(colors.background, scanSheetShape).padding(horizontal = 20.dp).padding(top = 20.dp, bottom = 12.dp),
                    horizontalAlignment = Alignment.CenterHorizontally, content = content,
                )
            }
            HeroBar({ scroll.value }, heroHeight, leading, trailing)
        }
        dock()
    }
}

/** The bar stays clear while the landscape stands under it, and takes the page's ground once the sheet reaches it. */
@Composable
internal fun HeroBar(scrolled: () -> Int, heroHeight: Dp, leading: @Composable () -> Unit, trailing: @Composable RowScope.() -> Unit) {
    val ground = Vinarium.colors.background
    val density = LocalDensity.current
    val covered by remember(heroHeight) { derivedStateOf { scrolled() > with(density) { (heroHeight - 100.dp).toPx() } } }
    val shown by animateFloatAsState(if (covered) 1f else 0f, label = "bar")
    Box(Modifier.fillMaxWidth().graphicsLayer { alpha = shown }.background(Brush.verticalGradient(0.75f to ground.copy(alpha = 0.96f), 1f to ground.copy(alpha = 0f))).statusBarsPadding().height(64.dp))
    ScreenBar("", leading = leading, trailing = trailing)
}

/** The landscape of a drink, filling the head of a page. */
@Composable
fun DrinkLandscape(look: WineDetail, modifier: Modifier = Modifier) =
    VineyardPhoto(remember(look) { WineDetailContent.Hero.of(look).photo }, VineyardLayout.Sheet, modifier.fillMaxSize())

/** The title at the head of a sheet of the flow. */
@Composable
fun BottleScanTitle(title: String, modifier: Modifier = Modifier) = Text(
    title, modifier.fillMaxWidth().semantics { heading() },
    style = TextStyle(fontSize = 32.sp, lineHeight = 38.sp, fontWeight = FontWeight.Medium, fontFamily = Fonts.serif, letterSpacing = (-1.1).sp), color = Vinarium.colors.label, textAlign = TextAlign.Center,
)

/** What the page offers next, at its foot: the wine button, and a link under it when there is another way out. */
@Composable
fun BottleScanDock(
    /** Null leaves the link alone. */
    title: String?,
    /** A line that explains why the button waits. */
    warning: String? = null,
    enabled: Boolean = true,
    isWorking: Boolean = false,
    link: String? = null,
    onLink: () -> Unit = {},
    onClick: () -> Unit = {},
) {
    val colors = Vinarium.colors
    Column(
        Modifier.fillMaxWidth().background(colors.background).navigationBarsPadding().padding(horizontal = 20.dp).padding(top = 12.dp, bottom = if (link == null) 8.dp else 0.dp),
        Arrangement.spacedBy(3.dp), Alignment.CenterHorizontally,
    ) {
        if (warning != null) Text(warning, Modifier.padding(bottom = 6.dp), style = Vinarium.type.subheadline, color = colors.scanWarning, textAlign = TextAlign.Center)
        if (title != null) ActionWorking(isWorking) {
            Box(
                Modifier.fillMaxWidth().heightIn(min = 53.dp).background(colors.wineButton.copy(alpha = if (enabled) 1f else 0.5f), CircleShape).semantics { contentDescription = title }.plainClickable(enabled && !isWorking, onClick = onClick), Alignment.Center,
            ) {
                CompositionLocalProvider(LocalContentColor provides Color.White.copy(alpha = if (enabled) 1f else 0.5f)) {
                    WorkingLabel { Text(title, Modifier.padding(horizontal = 14.dp, vertical = 11.dp), style = Vinarium.type.headline, textAlign = TextAlign.Center) }
                }
            }
        }
        if (link != null) WineLink(link, enabled = !isWorking, onClick = onLink)
    }
}

/** A choice that is only its words, in the wine red. */
@Composable
fun WineLink(title: String, modifier: Modifier = Modifier, style: TextStyle = Vinarium.type.body, enabled: Boolean = true, inset: Dp = 16.dp, onClick: () -> Unit) = Box(
    modifier.heightIn(min = 44.dp).plainClickable(enabled, onClick = onClick).padding(horizontal = inset), Alignment.Center,
) { Text(title, style = style.copy(fontWeight = FontWeight.Medium), color = Vinarium.colors.wineInk, textAlign = TextAlign.Center) }

@Preview
@Composable
private fun BottleScanSheetPreview() = PreviewSurface {
    BottleScanSheet(163.dp, { DrinkLandscape(BottleScanFixtures.bottle.look) }, dock = { BottleScanDock("Réessayer", link = "Plus tard") }) { BottleScanTitle("Vérifier les bouteilles") }
}
