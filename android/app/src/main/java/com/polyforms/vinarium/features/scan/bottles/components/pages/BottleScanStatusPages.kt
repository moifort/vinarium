package com.polyforms.vinarium.features.scan.bottles.components.pages

import androidx.compose.animation.core.EaseInOut
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanDock
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanSheet
import com.polyforms.vinarium.features.scan.bottles.components.organisms.BottleScanTitle
import com.polyforms.vinarium.features.scan.bottles.components.organisms.DrinkLandscape
import com.polyforms.vinarium.features.scan.bottles.components.organisms.ScannedBottleStack
import com.polyforms.vinarium.features.scan.bottles.scene
import com.polyforms.vinarium.features.scan.bottles.unknownDrink
import com.polyforms.vinarium.features.wines.WineDetail
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.reduceMotion
import com.polyforms.vinarium.shared.track

private val WAIT_HERO = 447.dp
private val FAILURE_HERO = 300.dp

/** The time the photo is read, or the bottles are added: the landscape, the bottles once they are known, and a thin bar running. */
@Composable
fun BottleScanWaitPage(title: String, /** The bottles being added; empty while the photo is read. */ looks: List<WineDetail>, /** Null when there is no going back. */ onClose: (() -> Unit)? = null) = BottleScanSheet(
    WAIT_HERO,
    {
        DrinkLandscape(looks.scene())
        ScannedBottleStack(looks, 165.dp, Modifier.align(Alignment.BottomCenter).padding(bottom = 46.dp))
    },
    leading = { if (onClose != null) ToolbarIconButton(L("Annuler"), "xmark", onClick = onClose) },
) {
    BottleScanTitle(title)
    WineProgressBar(Modifier.padding(top = 28.dp))
}

/** A thin bar whose wine red part goes back and forth while something runs. */
@Composable
private fun WineProgressBar(modifier: Modifier) {
    val (track, ink) = Vinarium.colors.secondaryBackground to Vinarium.colors.wineInk
    val spoken = L("Chargement")
    val run = if (reduceMotion() || LocalInspectionMode.current) remember { mutableFloatStateOf(0.5f) }
    else rememberInfiniteTransition(label = "run").animateFloat(0f, 1f, infiniteRepeatable(tween(1100, easing = EaseInOut), RepeatMode.Reverse), label = "run")
    Canvas(modifier.size(200.dp, 4.dp).clearAndSetSemantics {
        contentDescription = spoken
        progressBarRangeInfo = ProgressBarRangeInfo.Indeterminate
    }) {
        val part = Size(90.dp.toPx(), size.height)
        drawRoundRect(track, cornerRadius = CornerRadius(size.height / 2))
        drawRoundRect(ink, Offset((size.width - part.width) * run.value, 0f), part, CornerRadius(size.height / 2))
    }
}

/** The photo gave nothing: no label on it, or no answer about it, and then the same one can be sent again. */
@Composable
fun BottleScanFailurePage(isUnread: Boolean, onRetry: () -> Unit, onRetake: () -> Unit, onClose: () -> Unit) = BottleScanSheet(
    FAILURE_HERO, { DrinkLandscape(unknownDrink) },
    leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose) },
    dock = {
        if (isUnread) BottleScanDock(L("Réessayer"), link = L("Reprendre la photo"), onLink = onRetake, onClick = onRetry)
        else BottleScanDock(L("Reprendre la photo"), onClick = onRetake)
    },
) {
    Icon(Symbol("photo"), null, Modifier.padding(top = 14.dp).size(48.dp), tint = Vinarium.colors.wineInk)
    BottleScanTitle(if (isUnread) L("Lecture impossible") else L("Aucune étiquette détectée"), Modifier.padding(top = 14.dp))
    Text(
        if (isUnread) L("La photo n'a pas pu être analysée. Elle peut être relue sans la reprendre.") else L("De plus près, étiquettes tournées vers l'appareil, la lecture réussit mieux."),
        Modifier.padding(top = 14.dp).widthIn(max = 300.dp), style = Vinarium.type.body, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center,
    )
}

@Preview
@Composable
private fun BottleScanWaitPagePreview() = PreviewSurface { BottleScanWaitPage("Ajout en cours", BottleScanFixtures.mixed.map { it.look }) }

@Preview
@Composable
private fun BottleScanFailurePagePreview() = PreviewSurface { BottleScanFailurePage(true, {}, {}) {} }
