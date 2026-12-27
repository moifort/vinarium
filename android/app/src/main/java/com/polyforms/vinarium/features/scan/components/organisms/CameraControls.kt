package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.features.scan.CameraGuidance
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/** What stands for the material a control is drawn on, over a live picture. */
private val veil = Color(0x73282828)

/** A round control over the camera: the cross, the torch. */
@Composable
fun CameraDisc(title: String, symbol: String, isOn: Boolean = false, onClick: () -> Unit) = Box(
    Modifier.size(44.dp).clip(CircleShape).background(if (isOn) Color.White else veil).semantics { selected = isOn }.clickable(role = Role.Button, onClick = onClick),
    contentAlignment = Alignment.Center,
) { Icon(Symbol(symbol), title, Modifier.size(24.dp), tint = if (isOn) Vinarium.colors.orange else Color.White) }

/** The shutter: green once the picture is sharp, pressed while it shoots. */
@Composable
fun Shutter(isReady: Boolean, isShooting: Boolean, modifier: Modifier = Modifier, onShoot: () -> Unit) {
    val ring by animateColorAsState(if (isReady) Vinarium.colors.green else Color.White, tween(200), label = "ring")
    val press by animateFloatAsState(if (isShooting) 0.85f else 1f, tween(150), label = "press")
    val title = L("Prendre la photo")
    Box(modifier.size(72.dp).semantics { contentDescription = title }.plainClickable(onClick = onShoot).drawBehind {
        val line = 4.dp.toPx()
        drawCircle(ring, 36.dp.toPx(), style = Stroke(line))
        drawCircle(Color.White, 30.dp.toPx() * press)
    })
}

/** The one thing to do before the photo, or that it can be taken. */
@Composable
fun CameraGuidancePill(guidance: CameraGuidance, /** What to frame, while nothing else needs saying. */ framing: String, modifier: Modifier = Modifier) {
    val touch = LocalHapticFeedback.current
    LaunchedEffect(guidance) { if (guidance == CameraGuidance.READY) touch.performHapticFeedback(HapticFeedbackType.SegmentTick) }
    val (symbol, words) = when (guidance) {
        CameraGuidance.FRAMING -> null to framing
        CameraGuidance.TOO_DARK -> "bolt.fill" to L("Trop sombre")
        CameraGuidance.GLARE -> "sun.max.fill" to L("Trop de reflets")
        CameraGuidance.MOVING -> "hand.raised.fill" to L("Image instable")
        CameraGuidance.READY -> "checkmark.circle.fill" to L("Image nette")
    }
    Row(modifier.padding(horizontal = 16.dp).background(veil, CircleShape).padding(horizontal = 14.dp, vertical = 8.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
        if (symbol != null) Icon(Symbol(symbol), null, Modifier.size(18.dp), tint = guidance.tint)
        FittedText(words, Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold, color = Color.White))
    }
}

internal val CameraGuidance.tint: Color
    @Composable @ReadOnlyComposable get() = when (this) {
        CameraGuidance.FRAMING -> Color.White
        CameraGuidance.READY -> Vinarium.colors.green
        else -> Vinarium.colors.yellow
    }

@Preview
@Composable
private fun CameraControlsPreview() = PreviewSurface(dark = true) {
    Column(Modifier.padding(16.dp), Arrangement.spacedBy(16.dp)) {
        CameraDisc("Lampe", "bolt.fill", isOn = true) {}
        Shutter(isReady = true, isShooting = false) {}
        CameraGuidancePill(CameraGuidance.READY, "")
    }
}
