package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.CaseTag
import com.polyforms.vinarium.shared.components.atoms.FittedText
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/** On a dark ground the wine red sinks into the capsule. */
private val sign: Color @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) Color.White else Vinarium.colors.wineInk

/** The usual sizes of a wine case, for one that does not say its own. "Autre" starts from a bottle per case, to count from there. */
@Composable
fun CaseSizeChoices(modifier: Modifier = Modifier, cases: Int = 1, ground: Color = Vinarium.colors.secondaryBackground, onCount: (Int) -> Unit) {
    val each = maxOf(cases, 1)
    Row(modifier.fillMaxWidth(), Arrangement.spacedBy(7.dp)) {
        for (count in listOf(3, 6, 12).map { it * each }) Choice("$count", ground, spoken = L("%lld bouteilles", count)) { onCount(count) }
        Choice(L("Autre"), ground) { onCount(each) }
    }
}

@Composable
private fun RowScope.Choice(label: String, ground: Color, spoken: String = label, onClick: () -> Unit) = Box(
    Modifier.weight(1f).heightIn(min = 44.dp).background(ground, CircleShape).semantics { contentDescription = spoken }.plainClickable(onClick = onClick), Alignment.Center,
) { FittedText(label, Vinarium.type.callout.copy(fontWeight = FontWeight.SemiBold, color = sign), least = 0.8f) }

/** How many bottles of one line: the number between its minus and plus. Below one, the line is dropped. */
@Composable
fun BottleCountStepper(count: Int, maxCount: Int, /** Below it, the minus rests. */ minCount: Int = 0, ground: Color = Vinarium.colors.secondaryBackground, onCount: (Int) -> Unit) {
    val title = L("Bouteilles")
    Row(
        Modifier.size(102.dp, 44.dp).drawBehind { drawRoundRect(ground, Offset(0f, 4.dp.toPx()), Size(size.width, 36.dp.toPx()), CornerRadius(18.dp.toPx())) }
            .clearAndSetSemantics {
                contentDescription = title
                progressBarRangeInfo = ProgressBarRangeInfo(count.toFloat(), minCount.toFloat()..maxCount.toFloat(), maxCount - minCount - 1)
                stateDescription = "$count"
                setProgress { asked ->
                    val next = if (asked > count) count + 1 else count - 1
                    (next in minCount..maxCount && asked != count.toFloat()).also { if (it) onCount(next) }
                }
            },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Sign("minus", count > minCount) { onCount(count - 1) }
        Text("$count", Modifier.weight(1f), style = Vinarium.type.callout.copy(fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum"), color = Vinarium.colors.label, textAlign = TextAlign.Center, maxLines = 1)
        Sign("plus", count < maxCount) { onCount(count + 1) }
    }
}

@Composable
private fun Sign(symbol: String, enabled: Boolean, onClick: () -> Unit) = Box(Modifier.size(38.dp, 44.dp).plainClickable(enabled, onClick = onClick), Alignment.Center) {
    Icon(Symbol(symbol), null, Modifier.size(19.dp), tint = sign.copy(alpha = if (enabled) 1f else 0.38f))
}

/** The wine case the photo showed, and how many bottles it adds; asked when nothing on the case says so. */
@Composable
fun ScanCaseCard(/** Null until the reader says how many. */ bottles: Int?, maxBottles: Int, modifier: Modifier = Modifier, onCount: (Int) -> Unit) {
    val colors = Vinarium.colors
    Column(modifier.fillMaxWidth().background(colors.secondaryBackground, RoundedCornerShape(17.dp)).padding(horizontal = 14.dp, vertical = 12.dp), Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), Arrangement.spacedBy(6.dp)) {
                CaseTag()
                Text(if (bottles == null) L("Combien de bouteilles ?") else L("Bouteilles"), style = Vinarium.type.headline, color = colors.label)
            }
            if (bottles != null) BottleCountStepper(bottles, maxBottles, minCount = 1, ground = colors.background, onCount = onCount)
        }
        if (bottles == null) CaseSizeChoices(ground = colors.background, onCount = onCount)
    }
}

@Preview
@Composable
private fun ScanCaseCardPreview() = PreviewSurface {
    Column(Modifier.padding(16.dp), Arrangement.spacedBy(16.dp)) {
        ScanCaseCard(6, 60) {}
        ScanCaseCard(null, 60) {}
    }
}
