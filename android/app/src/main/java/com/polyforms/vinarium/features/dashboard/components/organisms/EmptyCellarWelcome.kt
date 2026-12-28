package com.polyforms.vinarium.features.dashboard.components.organisms

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.scan.components.organisms.ScanLabelButton
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.organisms.SpinningBottle
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * The home of a cellar with nothing in it yet: a bottle turning on itself and the one gesture that
 * starts it all, scanning a label (`EmptyCellarWelcome.swift`).
 */
@Composable
fun EmptyCellarWelcome(modifier: Modifier = Modifier, onScan: () -> Unit) = Column(modifier.fillMaxWidth().padding(horizontal = 32.dp), horizontalAlignment = Alignment.CenterHorizontally) {
    SpinningBottle(330.dp)
    Text(
        L("La cave est vide"), Modifier.padding(top = 22.dp), fontSize = 28.sp, lineHeight = 34.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.4).sp, textAlign = TextAlign.Center,
        color = Vinarium.colors.label,
    )
    Text(
        L("Scanner une étiquette remplit la fiche de la première bouteille."), Modifier.padding(top = 6.dp).widthIn(max = 280.dp), style = Vinarium.type.subheadline, textAlign = TextAlign.Center,
        color = Vinarium.colors.secondaryLabel,
    )
    ScanLabelButton(Modifier.padding(top = 26.dp), onScan)
}

@Preview(showBackground = true)
@Composable
private fun EmptyCellarWelcomePreview() = PreviewSurface { EmptyCellarWelcome {} }
