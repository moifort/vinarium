package com.polyforms.vinarium.features.wines.components.organisms

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.EaseIn
import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.SnapshotStateMap
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.wines.BeverageAttachment
import com.polyforms.vinarium.features.wines.StoryStep
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.features.wines.components.molecules.AttachmentShelf
import com.polyforms.vinarium.features.wines.firstNames
import com.polyforms.vinarium.features.wines.withAttachments
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CellarTag
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.delay

/**
 * The bottle's life under its "Historique" title. Folded, it is a compact strip across the width: up to
 * four discs on a pink thread, the present on a disc filled with the wine's colour, then the drinking
 * window, a glass ringed by how much of it has gone, on a dotted thread. "Voir plus" unfolds it in place
 * into the full story, one row per step; a tap on a disc unfolds it too and lights that step's row a
 * moment. The strip fades out, the section grows and the story fades in, the discs never travelling. A
 * history of one or two steps stays unfolded, under a plain title.
 */
@Composable
fun WineTimeline(
    steps: List<StoryStep>,
    modifier: Modifier = Modifier,
    companions: List<TastingCompanion> = emptyList(),
    attachments: List<BeverageAttachment> = emptyList(),
    addedAttachmentID: String? = null,
    canAttach: Boolean = false,
    startsExpanded: Boolean = false,
    onEditCompany: () -> Unit = {},
    onOpen: (BeverageAttachment) -> Unit = {},
    onDelete: (BeverageAttachment) -> Unit = {},
) {
    var isExpanded by remember { mutableStateOf(startsExpanded) }
    var lit by remember { mutableStateOf<String?>(null) }
    val replays = remember { mutableStateMapOf<String, Int>() }
    val isFixed = steps.size <= 2
    val showsStory = isFixed || isExpanded
    val story = remember(steps, attachments) { steps.withAttachments(attachments) }
    val isStill = reduceMotion()
    LaunchedEffect(addedAttachmentID) { if (addedAttachmentID != null) isExpanded = true }
    LaunchedEffect(lit) {
        val step = lit ?: return@LaunchedEffect
        // The present already played as the story came in.
        if (steps.firstOrNull { it.id == step }?.state != StoryStep.State.Current) {
            delay(400)
            replays[step] = (replays[step] ?: 0) + 1
        }
        delay(700)
        lit = null
    }
    val full: @Composable () -> Unit = {
        Story(story, companions, canAttach, lit, replays, showsStory, onEditCompany, onOpen, onDelete)
    }
    Column(modifier.fillMaxWidth().padding(top = 12.dp, bottom = 13.dp)) {
        Header(isFixed, isExpanded, attachments.size.takeIf { !showsStory }) {
            isExpanded = !isExpanded
            lit = null
        }
        Spacer(Modifier.height(5.dp))
        if (isFixed) full()
        else AnimatedContent(
            isExpanded,
            transitionSpec = {
                if (isStill) EnterTransition.None togetherWith ExitTransition.None
                else (fadeIn(tween(250, 150, EaseOut)) togetherWith fadeOut(tween(140, easing = EaseIn))) using
                    SizeTransform(clip = false) { _, _ -> tween(390, easing = CubicBezierEasing(0.37f, 0f, 0.2f, 1f)) }
            },
            label = "history",
        ) { unfolded ->
            if (unfolded) full() else Strip(steps) { step ->
                isExpanded = true
                lit = step
            }
        }
    }
}

@Composable
private fun Header(isFixed: Boolean, isExpanded: Boolean, attachments: Int?, onToggle: () -> Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min = 44.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        Text(L("Historique"), Modifier.semantics { heading() }, style = sectionTitle, color = Vinarium.colors.label, maxLines = 1)
        if (attachments != null && attachments > 0) {
            val said = "${L("Pièces jointes")}, $attachments"
            Row(
                Modifier.height(22.dp).background(TimelineInks.attachmentGround, CircleShape).padding(horizontal = 7.dp).clearAndSetSemantics { contentDescription = said },
                Arrangement.spacedBy(3.dp), Alignment.CenterVertically,
            ) {
                Icon(Symbol("paperclip"), null, Modifier.size(14.dp), tint = TimelineInks.attachment)
                Text("$attachments", fontSize = 12.5.sp, lineHeight = 16.sp, fontWeight = FontWeight.SemiBold, color = TimelineInks.attachment)
            }
        }
        Spacer(Modifier.weight(1f))
        if (!isFixed) {
            val turn by animateFloatAsState(if (isExpanded) 180f else 0f, tween(320), label = "chevron")
            Row(Modifier.heightIn(min = 44.dp).plainClickable(onClick = onToggle), Arrangement.spacedBy(2.dp), Alignment.CenterVertically) {
                Text(L(if (isExpanded) "Voir moins" else "Voir plus"), style = TextStyle(fontSize = 15.sp, lineHeight = 20.sp, fontWeight = FontWeight.Medium, letterSpacing = (-0.28).sp), color = Vinarium.colors.wineInk, maxLines = 1)
                Icon(Symbol("chevron.down"), null, Modifier.size(19.dp).rotate(turn), tint = Vinarium.colors.wineInk)
            }
        }
    }
}

/** The titles of the wine page's sections. */
internal val sectionTitle = TextStyle(fontSize = 19.sp, lineHeight = 24.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.5).sp)

private val DISC = 38.dp

/** What happened, the first step and the latest ones, then the drinking window in place of the latest move. */
internal fun strip(steps: List<StoryStep>): List<StoryStep> {
    val most = 4
    val happened = steps.filter { !it.isWindow }
    val shown = if (happened.size > most) listOf(happened.first()) + happened.takeLast(most - 1) else happened
    val window = steps.firstOrNull { it.isWindow } ?: return shown
    return (if (shown.size == most) shown.filterIndexed { index, _ -> index != most - 2 } else shown) + window
}

@Composable
private fun Strip(steps: List<StoryStep>, onTap: (String) -> Unit) {
    val shown = remember(steps) { strip(steps) }
    val thread = TimelineInks.thread
    val stem = TimelineInks.stem
    Row(
        Modifier.fillMaxWidth().padding(bottom = 10.dp).drawBehind {
            if (shown.size < 2) return@drawBehind
            // From the first disc's centre to the present's, then dotted on to the window.
            val column = size.width / shown.size
            val present = if (shown.last().isWindow) shown.size - 2 else shown.size - 1
            val y = 7.dp.toPx() + DISC.toPx() / 2
            val width = 1.55.dp.toPx()
            val end = column * (present + 0.5f)
            if (present > 0) drawLine(Brush.horizontalGradient(listOf(thread.first, thread.second), column / 2, end), Offset(column / 2, y), Offset(end, y), width)
            if (shown.last().isWindow) drawLine(stem, Offset(end, y), Offset(size.width - column / 2, y), width, pathEffect = PathEffect.dashPathEffect(floatArrayOf(3.2.dp.toPx(), 3.dp.toPx())))
        },
    ) {
        for (step in shown) key(step.id) {
            val said = listOfNotNull(step.title, step.spokenDate).joinToString(", ")
            Column(
                Modifier.weight(1f).plainClickable(onClickLabel = L("Afficher les détails")) { onTap(step.id) }.clearAndSetSemantics { contentDescription = said }.padding(top = 7.dp),
                Arrangement.spacedBy(3.dp), Alignment.CenterHorizontally,
            ) {
                Jewel(step, isActive = true, replay = 0)
                Spacer(Modifier.height(2.dp))
                FittedText(
                    step.short ?: step.title,
                    TextStyle(fontSize = 12.5.sp, lineHeight = 16.sp, fontWeight = if (step.state == StoryStep.State.Current) FontWeight.SemiBold else FontWeight.Medium, letterSpacing = (-0.15).sp, color = Vinarium.colors.label),
                    least = 0.7f,
                )
                if (step.shortDate != null) FittedText(step.shortDate, TextStyle(fontSize = 11.5.sp, lineHeight = 14.sp, fontFeatureSettings = "tnum", color = Vinarium.colors.secondaryLabel), least = 0.7f)
            }
        }
    }
}

@Composable
private fun Story(
    steps: List<StoryStep>, companions: List<TastingCompanion>, canAttach: Boolean, lit: String?, replays: SnapshotStateMap<String, Int>, isActive: Boolean,
    onEditCompany: () -> Unit, onOpen: (BeverageAttachment) -> Unit, onDelete: (BeverageAttachment) -> Unit,
) {
    val thread = TimelineInks.thread
    val stem = TimelineInks.stem
    val span = max(steps.count { !it.isWindow } - 1, 1).toFloat()
    Column(Modifier.fillMaxWidth().padding(top = 7.dp, bottom = 4.dp)) {
        steps.forEachIndexed { index, step ->
            val next = steps.getOrNull(index + 1)
            key(step.id) {
                val ground by animateColorAsState(if (lit == step.id) Vinarium.colors.wineWash else Vinarium.colors.wineWash.copy(alpha = 0f), tween(if (lit == step.id) 250 else 400), label = "lit")
                Row(
                    Modifier.fillMaxWidth().then(if (next == null) Modifier else Modifier.heightIn(min = 58.dp)).drawBehind {
                        // The thread from one disc down to the next: pink, deepening along the story, or dotted towards the window.
                        if (next == null) return@drawBehind
                        val (x, top) = DISC.toPx() / 2 to DISC.toPx()
                        if (next.isWindow) drawLine(stem, Offset(x, top + 4.dp.toPx()), Offset(x, size.height - 4.dp.toPx()), 1.5.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(3.2.dp.toPx(), 3.dp.toPx())))
                        else drawLine(
                            Brush.verticalGradient(listOf(lerp(thread.first, thread.second, index / span), lerp(thread.first, thread.second, (index + 1) / span)), top, size.height),
                            Offset(x, top), Offset(x, size.height), 1.6.dp.toPx(),
                        )
                    },
                    Arrangement.spacedBy(15.dp), if (step.isWindow) Alignment.CenterVertically else Alignment.Top,
                ) {
                    Jewel(step, isActive, replays[step.id] ?: 0, Modifier.plainClickable { replays[step.id] = (replays[step.id] ?: 0) + 1 }.clearAndSetSemantics {})
                    Column(
                        Modifier.weight(1f).drawBehind {
                            val (x, y) = 9.dp.toPx() to 5.dp.toPx()
                            drawRoundRect(ground, Offset(-x, -y), Size(size.width + 2 * x, size.height + 2 * y - (if (next == null) 0f else 14.dp.toPx())), CornerRadius(12.dp.toPx()))
                        }.padding(top = if (step.isWindow) 0.dp else 1.dp, bottom = if (next == null) 0.dp else 14.dp),
                        Arrangement.spacedBy(1.dp),
                    ) { Told(step, companions, canAttach, onEditCompany, onOpen, onDelete) }
                }
            }
        }
    }
}

@Composable
private fun Told(
    step: StoryStep, companions: List<TastingCompanion>, canAttach: Boolean,
    onEditCompany: () -> Unit, onOpen: (BeverageAttachment) -> Unit, onDelete: (BeverageAttachment) -> Unit,
) {
    val isPlain = step.attachments.isEmpty() && step.id != "tasted"
    val said = if (isPlain) spoken(step) else null
    Column(if (said != null) Modifier.clearAndSetSemantics { contentDescription = said } else Modifier, Arrangement.spacedBy(1.dp)) {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
            Text(step.title, Modifier.weight(1f).alignByBaseline(), style = TextStyle(fontSize = 15.sp, lineHeight = 19.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.28).sp), color = Vinarium.colors.label)
            if (step.date != null) Text(
                step.date, Modifier.alignByBaseline().semantics { contentDescription = step.spokenDate ?: step.date },
                style = TextStyle(fontSize = 12.sp, lineHeight = 16.sp, letterSpacing = (-0.15).sp, fontFeatureSettings = "tnum"), color = Vinarium.colors.secondaryLabel, maxLines = 1,
            )
        }
        if (step.id == "tasted" && companions.isNotEmpty()) Text(L("Avec %@", companions.firstNames), Modifier.plainClickable(onClick = onEditCompany), style = Vinarium.type.footnote, color = Vinarium.colors.secondaryLabel)
        if (step.attachments.isNotEmpty()) AttachmentShelf(step.attachments, canAttach, Modifier.padding(top = 7.dp), onOpen, onDelete)
        if (step.slot != null) Badges(step.slot, step.detail, Modifier.padding(top = 4.dp))
        else if (step.detail != null) Detail(step.detail)
    }
}

private fun spoken(step: StoryStep): String {
    val slot = when (val slot = step.slot) {
        null -> null
        is StoryStep.Slot.Single -> listOfNotNull(slot.stop.namedCellar?.name, slot.stop.place.spoken).joinToString(", ")
        is StoryStep.Slot.Move -> L("De %@ vers %@", slot.from.text, slot.to.arriving(slot.from).text)
    }
    return listOfNotNull(step.title, step.spokenDate, slot, step.detail).joinToString(", ")
}

@Composable
private fun Detail(text: String) = Text(text, style = Vinarium.type.footnote.copy(letterSpacing = (-0.1).sp), color = Vinarium.colors.secondaryLabel)

/** The slot or the move, then the detail beside it when both fit. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Badges(slot: StoryStep.Slot, detail: String?, modifier: Modifier = Modifier) {
    FlowRow(modifier, Arrangement.spacedBy(6.dp), Arrangement.spacedBy(4.dp), itemVerticalAlignment = Alignment.CenterVertically) {
        when (slot) {
            is StoryStep.Slot.Single -> StopBadges(slot.stop)
            is StoryStep.Slot.Move -> {
                StopBadges(slot.from)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Symbol("arrow.right"), null, Modifier.size(14.dp), tint = Vinarium.colors.secondaryLabel)
                    StopBadges(slot.to.arriving(slot.from))
                }
            }
        }
        if (detail != null) Detail("· $detail")
    }
}

/** The cellar when it must be told, then the slot. Only a cellar's name gives way. */
@Composable
private fun StopBadges(stop: StoryStep.Stop) {
    val ink = if (Vinarium.colors.isDark) Color(0xFFD2D0D5) else Color(0xFF8B2442)
    Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
        stop.namedCellar?.let { CellarTag(it.name, it.id, Modifier.weight(1f, fill = false)) }
        SlotTag(stop.place, ink = ink, cellarID = stop.cellar?.id)
    }
}

/** A disc of the story. The present plays its symbol as its layout comes on screen, and each on a tap. */
@Composable
private fun Jewel(step: StoryStep, isActive: Boolean, replay: Int, modifier: Modifier = Modifier) {
    val colors = Vinarium.colors
    val (isDark, ground) = colors.isDark to colors.background
    val inks = TimelineInks
    val (discGround, nodeInk, stem, accent) = listOf(inks.discGround, inks.node, inks.stem, inks.accent)
    val (attachmentGround, wine) = inks.attachmentGround to colors.wine
    Box(
        modifier.size(DISC).drawBehind {
            val radius = size.minDimension / 2
            fun halo(by: Float, color: Color) = drawCircle(color, radius + by * density)
            when (val state = step.state) {
                StoryStep.State.Past -> if (step.attachments.isNotEmpty()) drawCircle(attachmentGround) else {
                    halo(3f, ground)
                    drawCircle(Brush.linearGradient(if (isDark) listOf(discGround, discGround) else listOf(lerp(discGround, wine, 0.16f), discGround)))
                    if (!isDark) drawCircle(wine.copy(alpha = 0.13f), radius - 0.35f * density, style = Stroke(0.7f * density))
                }
                StoryStep.State.Current -> {
                    if (!isDark) drawCircle(
                        Brush.radialGradient(0.6f to Color(0xFFB51A47).copy(alpha = 0.15f), 1f to Color.Transparent, center = center + Offset(0f, 3 * density), radius = radius + 11 * density),
                        radius + 11 * density, center + Offset(0f, 3 * density),
                    )
                    halo(4f, stem)
                    halo(2.5f, ground)
                    drawCircle(Brush.linearGradient(if (isDark) listOf(wine, wine) else listOf(Color(0xFFBC4768), Color(0xFF801438))))
                }
                is StoryStep.State.Window -> {
                    halo(3f, ground)
                    drawCircle(stem, radius - 0.7f * density, style = Stroke(1.4f * density))
                    val gone = state.progress ?: 0f
                    val inset = 0.6f * density
                    if (gone > 0) drawArc(accent, -90f, 360 * min(gone, 1f), false, Offset(inset, inset), Size(size.width - 2 * inset, size.height - 2 * inset), style = Stroke(2.4f * density, cap = StrokeCap.Round))
                }
            }
        },
        contentAlignment = Alignment.Center,
    ) {
        val isCurrent = step.state == StoryStep.State.Current
        if (step.id == "tasted" && isCurrent) return@Box ToastingGlass(isActive, replay)
        val scale = remember { Animatable(1f) }
        val plays = replay > 0 || (isCurrent && isActive)
        val isStill = reduceMotion()
        LaunchedEffect(replay, plays) {
            if (!plays || isStill) return@LaunchedEffect
            if (replay == 0) delay(150)
            scale.animateTo(1.18f, tween(140))
            scale.animateTo(1f, Motion.bouncy())
        }
        Icon(
            Symbol(step.symbol), null,
            Modifier.size(20.dp).graphicsLayer {
                scaleX = scale.value
                scaleY = scale.value
            },
            tint = if (isCurrent) Color.White else if (step.attachments.isNotEmpty()) inks.attachment else nodeInk,
        )
    }
}

private object TimelineInks {
    private val isDark @Composable @ReadOnlyComposable get() = Vinarium.colors.isDark
    val thread @Composable @ReadOnlyComposable get() = if (isDark) Color(0xFF411422) to Color(0xFF8B2442) else Color(0xFFEDCBD6) to Color(0xFFBF5A7C)

    /** The arc round the window's glass: how much of the window has gone. */
    val accent @Composable @ReadOnlyComposable get() = if (isDark) Color(0xFFD95674) else Color(0xFF8B2442)

    /** The ring round the present's disc. */
    val stem @Composable @ReadOnlyComposable get() = if (isDark) Color(0xFF631E35) else Color(0xFFDDB8C3)
    val discGround @Composable @ReadOnlyComposable get() = if (isDark) Color(0xFF2A1019) else Color(0xFFF9EDF1)
    val node @Composable @ReadOnlyComposable get() = if (isDark) Color(0xFFD98197) else Color(0xFF8F2B4C)
    val attachment @Composable @ReadOnlyComposable get() = if (isDark) Color(0xFFD1ADFF) else Color(0xFF673C92)
    val attachmentGround @Composable @ReadOnlyComposable get() = if (isDark) Color(0xFF2E2140) else Color(0xFFF1E9FF)
}

@Preview(showBackground = true)
@Composable
private fun WineTimelinePreview() = PreviewSurface {
    Column(Modifier.padding(horizontal = 24.dp)) {
        WineTimeline(WineDetailFixtures.complete.timeline)
        WineTimeline(WineDetailFixtures.complete.timeline, attachments = WineDetailFixtures.complete.attachments, startsExpanded = true)
    }
}
