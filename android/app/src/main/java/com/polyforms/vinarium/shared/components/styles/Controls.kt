package com.polyforms.vinarium.shared.components.styles

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.minimumInteractiveComponentSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import kotlinx.coroutines.delay

@Composable
fun VinariumDivider(modifier: Modifier = Modifier) =
    HorizontalDivider(modifier, thickness = 0.5.dp, color = Vinarium.colors.separator)

/** `.borderedProminent` at `.controlSize(.large)`: the page's main action, as wide as the page. */
@Composable
fun ProminentButton(
    title: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    isBusy: Boolean = false,
    fill: Color = Vinarium.colors.accent,
    onClick: () -> Unit,
) {
    Button(
        onClick,
        modifier.fillMaxWidth().heightIn(min = 50.dp).then(if (isBusy) Modifier.semantics { contentDescription = title } else Modifier),
        enabled = enabled && !isBusy,
        shape = CircleShape,
        colors = ButtonDefaults.buttonColors(
            containerColor = fill,
            contentColor = Color.White,
            // Busy, it keeps its look: only a missing entry greys it.
            disabledContainerColor = if (isBusy) fill else Vinarium.colors.fill,
            disabledContentColor = Vinarium.colors.tertiaryLabel,
        ),
    ) {
        if (isBusy) {
            CircularProgressIndicator(Modifier.size(20.dp), color = Color.White, strokeWidth = 2.dp)
        } else {
            Text(title, style = Vinarium.type.headline)
        }
    }
}

/** `.bordered` at `.controlSize(.large)`: a second choice, its words in the accent over a grey fill. */
@Composable
fun BorderedButton(title: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    val colors = Vinarium.colors
    Box(
        modifier.clip(CircleShape).background(colors.tertiaryFill).clickable(enabled, role = Role.Button, onClick = onClick)
            .heightIn(min = 50.dp).padding(horizontal = 20.dp, vertical = 8.dp),
        contentAlignment = Alignment.Center,
    ) { Text(title, style = Vinarium.type.body, color = if (enabled) colors.accent else colors.tertiaryLabel, textAlign = TextAlign.Center) }
}

/** `.buttonStyle(.plain)`: a tap with no ripple, for what draws its own shape. */
@Composable
fun Modifier.plainClickable(enabled: Boolean = true, onClickLabel: String? = null, role: Role? = Role.Button, onClick: () -> Unit): Modifier =
    clickable(null, null, enabled, onClickLabel, role, onClick = onClick)

/** A link or a small button that is only its words, in the accent, with a finger's height around it. */
@Composable
fun TextLink(title: String, modifier: Modifier = Modifier, style: TextStyle = Vinarium.type.body, color: Color = Vinarium.colors.accent, enabled: Boolean = true, onClick: () -> Unit) =
    Text(
        title,
        modifier.minimumInteractiveComponentSize().plainClickable(enabled, onClick = onClick),
        style = style,
        color = if (enabled) color else Vinarium.colors.tertiaryLabel,
        textAlign = TextAlign.Center,
    )

/** `Stepper`: a minus and a plus in one grey capsule, each stopping at its end of the range. */
@Composable
fun Stepper(value: Int, range: IntRange, less: String, more: String, onChange: (Int) -> Unit) {
    Row(Modifier.clip(CircleShape).background(Vinarium.colors.tertiaryFill), verticalAlignment = Alignment.CenterVertically) {
        StepperHalf("minus", less, value > range.first) { onChange(value - 1) }
        Box(Modifier.size(width = 1.dp, height = 18.dp).background(Vinarium.colors.separator))
        StepperHalf("plus", more, value < range.last) { onChange(value + 1) }
    }
}

@Composable
private fun StepperHalf(symbol: String, label: String, enabled: Boolean, onClick: () -> Unit) {
    val colors = Vinarium.colors
    val touches = remember { MutableInteractionSource() }
    val isHeld by touches.collectIsPressedAsState()
    val isEnabled by rememberUpdatedState(enabled)
    val step by rememberUpdatedState(onClick)
    var hasRepeated by remember { mutableStateOf(false) }
    // Held down, it goes on by itself, as on iOS; lifting the finger then adds nothing.
    LaunchedEffect(isHeld) {
        if (!isHeld) {
            hasRepeated = false
            return@LaunchedEffect
        }
        delay(500)
        while (isEnabled) {
            hasRepeated = true
            step()
            delay(90)
        }
    }
    Box(
        Modifier.size(width = 48.dp, height = 44.dp)
            .clickable(touches, LocalIndication.current, enabled, role = Role.Button) {
                if (!hasRepeated) step()
            },
        contentAlignment = Alignment.Center,
    ) {
        Icon(Symbol(symbol), label, Modifier.size(20.dp), tint = if (enabled) colors.label else colors.tertiaryLabel)
    }
}

/** `Picker` in `.segmented`: a grey track, the chosen segment raised. */
@Composable
fun <T> SegmentedControl(
    options: List<T>,
    selection: T,
    label: (T) -> String,
    modifier: Modifier = Modifier,
    onSelect: (T) -> Unit,
) {
    val colors = Vinarium.colors
    BoxWithConstraints(
        // Taller with the text, never shorter.
        modifier.height(36.dp * LocalDensity.current.fontScale.coerceAtLeast(1f)).clip(CircleShape).background(colors.tertiaryFill).padding(2.dp),
    ) {
        val segment = maxWidth / options.size
        val offset by animateDpAsState(segment * options.indexOf(selection).coerceAtLeast(0), label = "segment")
        val raised = RoundedCornerShape(16.dp)
        Box(
            Modifier.offset { IntOffset(offset.roundToPx(), 0) }.width(segment).fillMaxHeight().shadow(1.dp, raised)
                .background(if (colors.isDark) Color(0xFF636366) else Color.White, raised),
        )
        Row(Modifier.fillMaxWidth().fillMaxHeight().selectableGroup()) {
            options.forEach { option ->
                Box(
                    Modifier.weight(1f).fillMaxHeight()
                        .selectable(option == selection, null, null, role = Role.RadioButton) { onSelect(option) },
                    contentAlignment = Alignment.Center,
                ) {
                    val weight = if (option == selection) FontWeight.SemiBold else FontWeight.Medium
                    Text(label(option), style = Vinarium.type.footnote.copy(fontWeight = weight), color = colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}

@Preview(showBackground = true)
@Composable
private fun ControlsPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        ProminentButton("Continuer") {}
        ProminentButton("Continuer", enabled = false) {}
        ProminentButton("Continuer", isBusy = true) {}
        BorderedButton("Exporter") {}
        TextLink("Mon compte") {}
        Stepper(1, 1..26, "Moins", "Plus") {}
        SegmentedControl(listOf(1, 2, 3), 2, Int::toString) {}
    }
}
