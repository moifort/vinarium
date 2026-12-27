package com.polyforms.vinarium.features.scan.bottles.components.organisms

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.DetectedWine
import com.polyforms.vinarium.features.scan.components.organisms.BottleCountStepper
import com.polyforms.vinarium.features.scan.components.organisms.CaseSizeChoices
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CaseTag
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import kotlinx.coroutines.launch

private val DROP_WIDTH = 96.dp

/**
 * One line of the checklist: the bottle as it was read (a tap corrects it), and how many of them on the
 * right. A swipe drops it: it keeps its place, faded, with a way back (`BottleChecklistRow.swift`).
 */
@Composable
fun BottleChecklistRow(wine: DetectedWine, isKept: Boolean, maxCount: Int, modifier: Modifier = Modifier, onCount: (Int) -> Unit, onToggle: () -> Unit, onCorrect: () -> Unit) {
    val scope = rememberCoroutineScope()
    val limit = with(LocalDensity.current) { DROP_WIDTH.toPx() }
    val shift = remember { Animatable(0f) }
    val drop = L("Écarter")
    fun dropLine() {
        scope.launch { shift.animateTo(0f, Motion.smooth()) }
        onToggle()
    }
    Box(modifier.height(IntrinsicSize.Min).clipToBounds().then(if (isKept) Modifier.semantics { customActions = listOf(CustomAccessibilityAction(drop) { dropLine(); true }) } else Modifier)) {
        if (shift.value < 0) Box(Modifier.align(Alignment.CenterEnd).width(DROP_WIDTH).fillMaxHeight().background(Vinarium.colors.red).plainClickable(onClick = ::dropLine), Alignment.Center) {
            Text(drop, style = Vinarium.type.subheadline, color = Color.White, maxLines = 1)
        }
        Column(
            Modifier.graphicsLayer { translationX = shift.value }.background(Vinarium.colors.background).draggable(
                rememberDraggableState { scope.launch { shift.snapTo((shift.value + it).coerceIn(-limit * 2.4f, 0f)) } }, Orientation.Horizontal, enabled = isKept,
                onDragStopped = { speed ->
                    if (shift.value < -limit * 1.8f) dropLine()
                    else shift.animateTo(if (speed < -400 || speed < 400 && shift.value < -limit / 2) -limit else 0f, Motion.smooth(), speed)
                },
            ).padding(horizontal = 20.dp),
        ) {
            Row(Modifier.heightIn(min = 102.dp).padding(vertical = 9.dp), Arrangement.spacedBy(7.dp), Alignment.CenterVertically) {
                Words(wine, isKept, Modifier.weight(1f), onCorrect)
                if (!isKept) WineLink(if (wine.count > 1 && !wine.needsCount) L("Rétablir (%lld)", wine.count) else L("Rétablir"), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), inset = 0.dp, onClick = onToggle)
                else if (!wine.needsCount) BottleCountStepper(wine.count, maxCount, onCount = onCount)
            }
            if (isKept && wine.needsCount) Column(Modifier.padding(start = BOTTLE_COLUMN + 10.dp, bottom = 13.dp), Arrangement.spacedBy(7.dp)) {
                Text(L("Combien de bouteilles ?"), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.scanWarning)
                CaseSizeChoices(cases = wine.cases, onCount = onCount)
            }
        }
    }
}

@Composable
private fun Words(wine: DetectedWine, isKept: Boolean, modifier: Modifier, onCorrect: () -> Unit) {
    val colors = Vinarium.colors
    val fade by animateFloatAsState(if (isKept) 1f else 0.54f, label = "kept")
    val hint = L("Corriger")
    Row(modifier.graphicsLayer { alpha = fade }.plainClickable(onClickLabel = hint, onClick = onCorrect), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Box(Modifier.width(BOTTLE_COLUMN), Alignment.Center) { ScannedBottle(wine.look, 84.dp, maxWidth = 52.dp) }
        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
            wine.producer?.let { Text(it, style = Vinarium.type.footnote, color = colors.secondaryLabel) }
            Text(wine.label.name, style = Vinarium.type.headline, color = colors.label)
            Text(wine.details, style = Vinarium.type.footnote, color = colors.secondaryLabel)
            if (wine.cases > 0) CaseTag(wine.cases, modifier = Modifier.padding(top = 2.dp))
            if (wine.inCellar > 0) Text(L("%lld déjà en cave", wine.inCellar), style = Vinarium.type.caption.copy(fontWeight = FontWeight.Medium), color = colors.wineInk)
        }
    }
}

@Preview
@Composable
private fun BottleChecklistRowPreview() = PreviewSurface {
    Column {
        BottleChecklistRow(BottleScanFixtures.withCases[0], true, 60, onCount = {}, onToggle = {}) {}
        BottleChecklistRow(BottleScanFixtures.withCases[1], true, 60, onCount = {}, onToggle = {}) {}
        BottleChecklistRow(BottleScanFixtures.mixed[0], false, 60, onCount = {}, onToggle = {}) {}
    }
}
