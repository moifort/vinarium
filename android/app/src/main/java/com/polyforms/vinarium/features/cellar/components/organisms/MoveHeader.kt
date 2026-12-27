package com.polyforms.vinarium.features.cellar.components.organisms

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.MoveRoute
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ActionWorking
import com.polyforms.vinarium.shared.components.atoms.CellarTag
import com.polyforms.vinarium.shared.components.atoms.SlotTag
import com.polyforms.vinarium.shared.components.atoms.SlotTagSize
import com.polyforms.vinarium.shared.components.atoms.WorkingLabel
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

sealed interface MoveState {
    data object Choosing : MoveState

    /** The move can be undone for this long, in milliseconds. */
    data class Undoable(val delay: Long) : MoveState
    data object Writing : MoveState
}

/** The top of the move's sheet: where the bottle leaves from and where it goes, and the way out, which undoes the move while it still can (`MoveHeader.swift`). */
@Composable
fun MoveHeader(route: MoveRoute, state: MoveState, modifier: Modifier = Modifier, onUndo: () -> Unit, onClose: () -> Unit) = Column(modifier) {
    Row(Modifier.fillMaxWidth().heightIn(min = 46.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(L("Déplacer"), Modifier.weight(1f).semantics { heading() }, style = Vinarium.type.title2.copy(fontWeight = FontWeight.Bold, letterSpacing = (-0.5).sp), color = Vinarium.colors.label)
        AnimatedContent(state != MoveState.Choosing, transitionSpec = { (fadeIn() + scaleIn(initialScale = 0.8f)) togetherWith (fadeOut() + scaleOut(targetScale = 0.8f)) }, contentAlignment = Alignment.CenterEnd, label = "way out") { isMoving ->
            if (isMoving) Undo(state, onUndo) else CloseDisc(onClose)
        }
    }
    val spoken = route.spoken
    CompositionLocalProvider(LocalContentColor provides Vinarium.colors.planLit) {
        Row(Modifier.heightIn(min = 26.dp).clearAndSetSemantics { contentDescription = spoken }, Arrangement.spacedBy(7.dp), Alignment.CenterVertically) {
            Side(route.from, Modifier.weight(1f, fill = false))
            Icon(Symbol(if (route.isExchange) "arrow.left.arrow.right" else "arrow.right"), null, Modifier.size(17.dp).alpha(0.8f))
            Side(route.to, Modifier.weight(1f, fill = false))
        }
    }
}

/** The grey disc that closes a sheet, touched on 44 dp. */
@Composable
fun CloseDisc(onClose: () -> Unit) {
    val name = L("Fermer")
    Box(Modifier.size(44.dp).offset(x = 6.dp).plainClickable(onClick = onClose).semantics { contentDescription = name }, contentAlignment = Alignment.Center) {
        Box(Modifier.size(32.dp).background(Vinarium.colors.secondaryFill, CircleShape), contentAlignment = Alignment.Center) { Icon(Symbol("xmark"), null, Modifier.size(19.dp), tint = Vinarium.colors.label) }
    }
}

@Composable
private fun Undo(state: MoveState, onUndo: () -> Unit) = ActionWorking(state == MoveState.Writing) {
    val fill = Vinarium.colors.secondaryFill
    val left = remember { Animatable(1f) }
    // The time left to undo, running out along the button.
    LaunchedEffect(state) {
        if (state is MoveState.Undoable) {
            left.snapTo(1f)
            left.animateTo(0f, tween(state.delay.toInt(), easing = LinearEasing))
        } else left.snapTo(0f)
    }
    Box(
        Modifier.height(36.dp).clip(CircleShape).background(fill).drawBehind { drawRect(fill, size = Size(size.width * left.value, size.height)) }
            .clickable(state is MoveState.Undoable, role = Role.Button, onClick = onUndo).padding(horizontal = 15.dp),
        contentAlignment = Alignment.Center,
    ) { WorkingLabel { Text(L("Annuler"), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.label) } }
}

/** A long name is cut, a slot never is. */
@Composable
private fun Side(side: MoveRoute.Side, modifier: Modifier) = Row(modifier, Arrangement.spacedBy(7.dp), Alignment.CenterVertically) {
    side.cellar?.let { CellarTag(it.name, it.id, Modifier.weight(1f, fill = false), large = true) }
    val ink = LocalContentColor.current
    if (side.slot == "") Canvas(Modifier.size(44.dp, 26.dp).alpha(0.5f)) {
        val line = 1.dp.toPx()
        drawRoundRect(ink, Offset(line / 2, line / 2), Size(size.width - line, size.height - line), CornerRadius(4.dp.toPx()), Stroke(line, pathEffect = PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 2.5.dp.toPx()))))
    } else if (side.slot != null) SlotTag(BottlePlace.Slot(side.slot), size = SlotTagSize.LARGE, ink = ink)
}

@Preview(showBackground = true)
@Composable
private fun MoveHeaderPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), Arrangement.spacedBy(16.dp)) {
        val from = MoveRoute.Side(MoveRoute.Cellar("bas", "Cave du bas"), "A01")
        MoveHeader(MoveRoute(from, MoveRoute.Side(slot = "")), MoveState.Choosing, onUndo = {}) {}
        MoveHeader(MoveRoute(from, MoveRoute.Side(slot = "B02"), isExchange = true), MoveState.Undoable(1800), onUndo = {}) {}
    }
}
