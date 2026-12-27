package com.polyforms.vinarium.shared.components.molecules

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** `ContentUnavailableView`: a symbol, a title, a sentence and at most one action, centred. */
@Composable
fun EmptyState(symbol: String, title: String, message: String, action: String? = null, onAction: () -> Unit = {}) {
    Column(
        Modifier.fillMaxSize().padding(horizontal = 32.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(Symbol(symbol), null, Modifier.size(48.dp), tint = Vinarium.colors.secondaryLabel)
        Text(title, style = Vinarium.type.title2, color = Vinarium.colors.label, textAlign = TextAlign.Center)
        Text(message, style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center)
        if (action != null) {
            Button(
                onAction,
                Modifier.padding(top = 12.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Vinarium.colors.wineButton, contentColor = Color.White),
            ) { Text(action, style = Vinarium.type.headline) }
        }
    }
}

/** Stands where an iOS screen is still to be ported: gone once docs/android-guide.md#parity is. */
@Composable
fun NotPortedYet(title: String) =
    EmptyState("iphone", title, L("Cet écran n'est pas encore disponible sur Android."))

@Preview
@Composable
private fun EmptyStatePreview() = PreviewSurface {
    EmptyState("arrow.down.app", "Mise à jour requise", "La dernière version est disponible.", action = "Mettre à jour")
}

@Preview
@Composable
private fun NotPortedYetPreview() = PreviewSurface(dark = true) { NotPortedYet("Cave") }
