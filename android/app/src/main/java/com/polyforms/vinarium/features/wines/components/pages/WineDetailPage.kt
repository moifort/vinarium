package com.polyforms.vinarium.features.wines.components.pages

import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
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
import com.polyforms.vinarium.features.wines.PeopleTarget
import com.polyforms.vinarium.features.wines.WineAction
import com.polyforms.vinarium.features.wines.WineCommentThread
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.features.wines.components.molecules.WineFactGrid
import com.polyforms.vinarium.features.wines.components.molecules.WineHeroRating
import com.polyforms.vinarium.features.wines.components.organisms.WineHeroScene
import com.polyforms.vinarium.features.wines.components.organisms.WineShortcuts
import com.polyforms.vinarium.features.wines.components.organisms.WineSummaryCards
import com.polyforms.vinarium.features.wines.components.organisms.WineTimeline
import com.polyforms.vinarium.features.wines.components.organisms.sectionTitle
import com.polyforms.vinarium.shared.Fonts
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.molecules.MessageBubble
import com.polyforms.vinarium.shared.components.molecules.MessageComposer
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.glass
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.ScreenBar
import kotlinx.coroutines.delay

/**
 * One drink's page: the bottle standing in its landscape up under the bar, then a sheet rising over the
 * landscape's foot with the wine's name in a serif, the domain and the vintage, its colour and region.
 * The cellar and tasting place precede the history and facts; comments and missing details close the
 * sheet. While the bottle is in the cellar, "Sortir de la cave" and the move stay at the foot of the
 * screen. Only what is known is drawn. The screen owns the sheets and the calls.
 */
@Composable
fun WineDetailPage(
    content: WineDetailContent,
    onBack: () -> Unit,
    onAction: (WineAction) -> Unit,
    onRefresh: suspend () -> Unit,
    /** Sends the viewer's comment; null erases it. True once the server took it. */
    onSaveComment: suspend (String?) -> Boolean,
    startsScrolled: Dp = 0.dp,
    title: String = "",
    bar: @Composable RowScope.() -> Unit = {},
) {
    val colors = Vinarium.colors
    val density = LocalDensity.current
    val scroll = rememberScrollState(with(density) { startsScrolled.roundToPx() })
    var isComposing by remember { mutableStateOf(false) }
    var revealed by remember { mutableIntStateOf(0) }
    val threadEnd = remember { BringIntoViewRequester() }
    val history = remember { BringIntoViewRequester() }
    LaunchedEffect(content.addedAttachmentID) {
        if (content.addedAttachmentID == null) return@LaunchedEffect
        // Let the unfolded history measure its new row before scrolling.
        delay(400)
        history.bringIntoView()
    }
    LaunchedEffect(isComposing, revealed) {
        if (!isComposing && revealed == 0) return@LaunchedEffect
        // The keyboard and the composer settle before the thread is aligned.
        delay(350)
        threadEnd.bringIntoView()
    }
    BackHandler(isComposing) { isComposing = false }
    Box(Modifier.fillMaxSize().background(colors.background)) {
        Column(Modifier.fillMaxSize().imePadding()) {
            PullToRefreshSurface(onRefresh, Modifier.weight(1f)) {
                Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
                    WineHeroScene(content.hero, HERO, bottleHeight = 292.dp, bottleTop = 68.dp)
                    Column(
                        Modifier.fillMaxWidth()
                            // The sheet rises over the foot of the landscape.
                            .layout { measurable, constraints ->
                                val placeable = measurable.measure(constraints)
                                val rise = 38.dp.roundToPx()
                                layout(placeable.width, placeable.height - rise) { placeable.place(0, -rise) }
                            }
                            .background(colors.background, RoundedCornerShape(topStart = 33.dp, topEnd = 33.dp)).padding(horizontal = 24.dp).padding(top = 27.dp, bottom = 32.dp),
                    ) {
                        Title(content, onAction) { isComposing = true }
                        when (content.phase) {
                            WineDetailContent.Phase.LOADING -> Box(Modifier.fillMaxWidth().padding(top = 60.dp), contentAlignment = Alignment.Center) {
                                CircularProgressIndicator(Modifier.size(22.dp), color = colors.secondaryLabel, strokeWidth = 2.5.dp)
                            }
                            // The title stays; a pull tries again.
                            WineDetailContent.Phase.FAILED -> Unit
                            else -> Details(content, isComposing, history, onAction) { isComposing = true }
                        }
                        Spacer(Modifier.height(1.dp).bringIntoViewRequester(threadEnd))
                        if (content.phase == WineDetailContent.Phase.LOADED) WineShortcuts(content, Modifier.padding(top = 28.dp), onAction)
                        if (!isComposing && content.showsDock) Spacer(Modifier.height(97.dp).navigationBarsPadding()) else Spacer(Modifier.navigationBarsPadding())
                    }
                }
            }
            if (isComposing) MessageComposer(content.myComment, onCancel = { isComposing = false }) { text ->
                onSaveComment(text).also { isSaved ->
                    if (isSaved) {
                        isComposing = false
                        if (text != null) revealed += 1
                    }
                }
            }
        }
        if (!isComposing && content.showsDock) Dock(Modifier.align(Alignment.BottomCenter), onAction)
        // The bar stays clear while the photo stands under it, and takes the page's ground once the sheet reaches it.
        val covered by remember { derivedStateOf { scroll.value > with(density) { (HERO - 78.dp).toPx() } } }
        val ground by animateFloatAsState(if (covered) 1f else 0f, label = "bar")
        Box(Modifier.fillMaxWidth().graphicsLayer { alpha = ground }.background(Brush.verticalGradient(0.75f to colors.background.copy(alpha = 0.96f), 1f to colors.background.copy(alpha = 0f))).statusBarsPadding().height(64.dp))
        ScreenBar(title, leading = { ToolbarIconButton(L("Retour"), "chevron.left", onClick = onBack) }, trailing = bar)
    }
}

/** The landscape's height, status bar included. */
private val HERO = 419.dp
private val WineDetailContent.showsDock get() = hero.isInCellar && phase == WineDetailContent.Phase.LOADED

@Composable
private fun Title(content: WineDetailContent, onAction: (WineAction) -> Unit, onComment: () -> Unit) {
    val (hero, colors) = content.hero to Vinarium.colors
    val isLoaded = content.phase == WineDetailContent.Phase.LOADED
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(
            hero.name, Modifier.semantics { heading() },
            style = TextStyle(fontSize = 34.sp, lineHeight = 41.sp, fontWeight = FontWeight.Medium, fontFamily = Fonts.serif, letterSpacing = (-1.4).sp), color = colors.label, textAlign = TextAlign.Center,
        )
        Box(Modifier.fillMaxWidth().heightIn(min = if (isLoaded) 44.dp else 0.dp)) {
            Column(Modifier.align(Alignment.Center).padding(horizontal = if (isLoaded && !hero.isInCellar) 44.dp else 0.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                if (hero.subtitle != null) Text(
                    hero.subtitle, Modifier.padding(top = 6.dp), style = TextStyle(fontSize = 17.sp, lineHeight = 22.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.45).sp),
                    color = colors.label, textAlign = TextAlign.Center,
                )
                if (hero.origin != null) Row(Modifier.padding(top = 6.dp), Arrangement.spacedBy(7.dp), Alignment.CenterVertically) {
                    Box(Modifier.size(10.dp).background(hero.swatch, CircleShape))
                    FittedText(hero.origin, Vinarium.type.subheadline.copy(color = colors.secondaryLabel), least = 0.85f)
                }
                // Wherever they show, the stars set or change the rating. A rating alone records no tasting.
                if (hero.isFavorite || hero.isInCellar || (hero.rating ?: 0) > 0) WineHeroRating(hero.rating ?: 0, hero.isFavorite, Modifier.padding(top = 12.dp)) { if (isLoaded) onAction(WineAction.Rate(it)) }
            }
            if (isLoaded) Box(Modifier.align(Alignment.BottomEnd).size(44.dp).plainClickable(onClick = onComment), contentAlignment = Alignment.Center) {
                Box(Modifier.size(38.dp).background(Color(0xFF1C1C1E), CircleShape), contentAlignment = Alignment.Center) { Icon(Symbol("text.bubble"), L("Commentaires"), Modifier.size(21.dp), tint = Color.White) }
            }
        }
    }
}

/** Everything under the title, once the wine has answered. */
@Composable
private fun Details(content: WineDetailContent, isComposing: Boolean, history: BringIntoViewRequester, onAction: (WineAction) -> Unit, onComment: () -> Unit) {
    WineSummaryCards(content, Modifier.padding(top = 19.dp).bleed(4.dp), onAction)
    if (content.timeline.isNotEmpty() || content.attachments.isNotEmpty()) WineTimeline(
        content.timeline, Modifier.bringIntoViewRequester(history), content.company, content.attachments, content.addedAttachmentID, content.canEdit,
        onEditCompany = { onAction(WineAction.AddPeople(PeopleTarget.COMPANY)) }, onOpen = { onAction(WineAction.OpenAttachment(it)) }, onDelete = { onAction(WineAction.DeleteAttachment(it)) },
    )
    if (content.facts.isNotEmpty() || content.canEdit) Block(L("Informations"), if (content.canEdit) L("modifier") else null, { onAction(WineAction.Edit) }) { WineFactGrid(content.facts) }
    val lines = remember(content.opinions, content.ownerName) { WineCommentThread.lines(content.opinions, content.ownerName) }
    val said = content.recommendation
    // With nothing said, the section is not drawn: the comment button starts the thread.
    if (said != null || lines.isNotEmpty()) Block(L("Commentaires")) {
        Column(Modifier.padding(top = 2.dp)) {
            if (said != null) MessageBubble(
                said.comment ?: L("Je te le conseille."), sender = said.person?.name ?: L("Conseillé"), action = if (content.canEdit) ({ onAction(WineAction.EditRecommendation) }) else null,
            )
            lines.forEachIndexed { index, line ->
                val isFirst = index == 0 && said == null
                when (line) {
                    is WineCommentThread.Line.Month -> Text(
                        WineCommentThread.monthTitle(line.month), Modifier.fillMaxWidth().padding(top = if (isFirst) 4.dp else 14.dp),
                        style = Vinarium.type.caption.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center,
                    )
                    // Two lines of one person sit close, as Messages runs them.
                    is WineCommentThread.Line.Other -> MessageBubble(
                        line.text, Modifier.padding(top = if (isFirst) 0.dp else if (line.showsName) 10.dp else 4.dp), sender = line.name, showsSender = line.showsName, showsAvatar = line.showsAvatar,
                    )
                    is WineCommentThread.Line.Mine -> {
                        val fade by animateFloatAsState(if (isComposing) 0.4f else 1f, Motion.smooth(), label = "mine")
                        MessageBubble(line.text, Modifier.padding(top = if (isFirst) 0.dp else 10.dp).graphicsLayer { alpha = fade }, isMine = true, action = if (isComposing) null else onComment)
                    }
                }
            }
        }
    }
}

/** As wide as the column and a little more on both sides. */
private fun Modifier.bleed(by: Dp) = layout { measurable, constraints ->
    val extra = by.roundToPx() * 2
    val placeable = measurable.measure(constraints.copy(minWidth = constraints.maxWidth + extra, maxWidth = constraints.maxWidth + extra))
    layout(constraints.maxWidth, placeable.height) { placeable.place(-extra / 2, 0) }
}

@Composable
private fun Block(title: String, detail: String? = null, action: () -> Unit = {}, content: @Composable () -> Unit) {
    Column(Modifier.padding(top = 18.dp, bottom = 4.dp), Arrangement.spacedBy(11.dp)) {
        Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
            Text(title, Modifier.alignByBaseline().semantics { heading() }, style = sectionTitle, color = Vinarium.colors.label)
            if (detail != null) Text(detail, Modifier.alignByBaseline().plainClickable(onClick = action), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.Medium), color = Vinarium.colors.wineInk)
        }
        content()
    }
}

/** Taking the bottle out, and moving it, at the foot of the screen over a fade. */
@Composable
private fun Dock(modifier: Modifier, onAction: (WineAction) -> Unit) {
    val colors = Vinarium.colors
    Row(
        modifier.fillMaxWidth().background(Brush.verticalGradient(0f to colors.background.copy(alpha = 0f), 0.5f to colors.background)).navigationBarsPadding()
            .padding(horizontal = 23.dp).padding(top = 34.dp, bottom = 6.dp),
        Arrangement.spacedBy(12.dp),
    ) {
        Row(
            Modifier.weight(1f).height(57.dp).background(colors.wineButton, CircleShape).plainClickable { onAction(WineAction.RemoveFromCellar) },
            Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
        ) {
            Icon(Symbol("arrow.up"), null, Modifier.size(22.dp), tint = Color.White)
            Text(L("Sortir de la cave"), style = Vinarium.type.headline.copy(letterSpacing = (-0.35).sp), color = Color.White, maxLines = 1)
        }
        Box(Modifier.size(57.dp).clip(CircleShape).glass().plainClickable { onAction(WineAction.Move) }, contentAlignment = Alignment.Center) {
            Icon(Symbol("arrow.left.arrow.right"), L("Déplacer"), Modifier.size(26.dp), tint = colors.label)
        }
    }
}

@Preview
@Composable
private fun WineDetailPagePreview() = PreviewSurface { WineDetailPage(WineDetailFixtures.complete, {}, {}, {}, { true }) }
