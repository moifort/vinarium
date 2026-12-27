package com.polyforms.vinarium.features.settings.components.molecules

import androidx.compose.foundation.text.selection.SelectionContainer

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.components.molecules.symbol
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import kotlinx.coroutines.delay

/** A code still open: until when, and the ways to hand it over or take it back (`InviteCodeCard.swift`). */
@Composable
fun InviteCodeCard(code: String, expiry: String?, onCopy: () -> Unit, onMail: () -> Unit, onRevoke: () -> Unit) {
    val colors = Vinarium.colors
    var isCopied by remember { mutableStateOf(false) }
    LaunchedEffect(isCopied) {
        if (!isCopied) return@LaunchedEffect
        delay(2_000)
        isCopied = false
    }
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 15.dp), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
        InvitationCode(code)
        Text(
            L("En attente"), Modifier.background(colors.orange.copy(alpha = 0.15f), CircleShape).padding(horizontal = 8.dp, vertical = 3.dp),
            style = Vinarium.type.caption2.copy(fontWeight = FontWeight.SemiBold), color = colors.orange,
        )
        if (expiry != null) Text(L("Valable jusqu'au %@", expiry), style = Vinarium.type.caption, color = colors.secondaryLabel, textAlign = TextAlign.Center)
        FlowRow(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
            Gesture(if (isCopied) L("Lien copié") else L("Copier le lien"), if (isCopied) "checkmark" else "link") {
                onCopy()
                isCopied = true
            }
            Gesture(L("E-mail"), "envelope", onClick = onMail)
            Gesture(L("Révoquer"), null, colors.red, onRevoke)
        }
    }
}

@Composable
private fun Gesture(title: String, symbol: String?, tint: Color = Vinarium.colors.accent, onClick: () -> Unit) =
    Row(Modifier.heightIn(min = 44.dp).plainClickable(onClick = onClick), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
        if (symbol != null) Icon(Symbol(symbol), null, Modifier.size(18.dp), tint = tint)
        Text(title, style = Vinarium.type.subheadline, color = tint)
    }

/** The code to type, spread so each letter reads. */
@Composable
fun InvitationCode(code: String, modifier: Modifier = Modifier) = SelectionContainer(modifier) {
    Text(
        code, Modifier.fillMaxWidth(), style = Vinarium.type.title.copy(fontFamily = FontFamily.Monospace, letterSpacing = 6.sp), color = Vinarium.colors.label, textAlign = TextAlign.Center,
    )
}

@Preview
@Composable
private fun InviteCodeCardPreview() = PreviewSurface { FormSection { InviteCodeCard("K7M2QX", "3 janv. 2027", {}, {}) {} } }
