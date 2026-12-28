package com.polyforms.vinarium.features.settings.components.pages

import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.FeedbackKind
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.ActionRow
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.PlainTextField
import com.polyforms.vinarium.shared.components.styles.SegmentedControl
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.FormPage
import com.polyforms.vinarium.shared.platform.PageExit
import com.polyforms.vinarium.shared.platform.ScreenBar

/** A problem or an idea, written and sent; then the thanks, in place of the form. */
@Composable
fun FeedbackPage(
    kind: FeedbackKind,
    message: String,
    isSent: Boolean,
    onKind: (FeedbackKind) -> Unit,
    onMessage: (String) -> Unit,
    onSend: () -> Unit,
    onClose: () -> Unit,
) {
    AnimatedContent(isSent, label = "feedback") { sent ->
        if (sent) Thanks(onClose) else Composer(kind, message, onKind, onMessage, onSend, onClose)
    }
}

@Composable
private fun Composer(
    kind: FeedbackKind,
    message: String,
    onKind: (FeedbackKind) -> Unit,
    onMessage: (String) -> Unit,
    onSend: () -> Unit,
    onClose: () -> Unit,
) {
    FormPage(L("Nous écrire"), onClose, PageExit.CLOSE) {
        val hint = when (kind) {
            FeedbackKind.BUG -> L("Décrivez ce que vous faisiez et ce qui s'est passé.")
            FeedbackKind.IDEA -> L("Dites-nous ce qui manque ou ce qui gagnerait à changer.")
        }
        FormSection(footer = hint) {
            SegmentedControl(
                FeedbackKind.entries,
                kind,
                { if (it == FeedbackKind.BUG) L("Problème") else L("Suggestion") },
                Modifier.fillMaxWidth().padding(12.dp),
                onSelect = onKind,
            )
        }
        FormSection {
            FormRow(divider = false) {
                PlainTextField(message, onMessage, L("Votre message"), Modifier.weight(1f), singleLine = false, minLines = 5, maxLines = 12)
            }
        }
        FormSection(
            footer = L("La version de l'application et le modèle d'appareil accompagnent le message. Ni votre nom ni votre adresse e-mail ne sont transmis."),
        ) {
            ActionRow(L("Envoyer"), null, enabled = message.isNotBlank(), onClick = onSend)
        }
    }
}

@Composable
private fun Thanks(onClose: () -> Unit) {
    val colors = Vinarium.colors
    Column(Modifier.fillMaxSize()) {
        ScreenBar(L("Nous écrire"), leading = { ToolbarIconButton(L("Terminé"), "xmark", onClick = onClose) })
        Column(
            Modifier.weight(1f).fillMaxWidth().padding(horizontal = 40.dp).semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite },
            verticalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterVertically),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Icon(Symbol("checkmark.circle.fill"), null, Modifier.size(84.dp), tint = colors.green)
            Text(L("Message envoyé"), style = Vinarium.type.title3, color = colors.label)
            Text(
                L("Merci, votre message nous aide à améliorer l'application."),
                style = Vinarium.type.subheadline,
                color = colors.secondaryLabel,
                textAlign = TextAlign.Center,
            )
        }
    }
}

@Preview
@Composable
private fun FeedbackPagePreview() = PreviewSurface { FeedbackPage(FeedbackKind.BUG, "", false, {}, {}, {}, {}) }

@Preview
@Composable
private fun FeedbackSentPreview() = PreviewSurface { FeedbackPage(FeedbackKind.IDEA, "", true, {}, {}, {}, {}) }
