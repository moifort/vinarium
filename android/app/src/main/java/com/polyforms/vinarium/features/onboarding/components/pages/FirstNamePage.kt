package com.polyforms.vinarium.features.onboarding.components.pages

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.RoundedTextField
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.ScreenBar

@Composable
fun FirstNamePage(firstName: String, onChange: (String) -> Unit, onNext: () -> Unit, onBack: () -> Unit) {
    val focus = remember { FocusRequester() }
    val isFilled = firstName.isNotBlank()
    LaunchedEffect(Unit) { focus.requestFocus() }
    Column(Modifier.fillMaxSize().navigationBarsPadding().imePadding()) {
        ScreenBar(L("Prénom"), leading = { ToolbarIconButton(L("Retour"), "chevron.left", onClick = onBack) })
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(
                L("Comment vous appelez-vous ?"),
                Modifier.semantics { heading() },
                style = Vinarium.type.title,
                color = Vinarium.colors.label,
            )
            Text(
                L("Votre prénom sert à personnaliser l'application."),
                style = Vinarium.type.subheadline,
                color = Vinarium.colors.secondaryLabel,
            )
            RoundedTextField(
                firstName,
                onChange,
                L("Prénom"),
                Modifier.padding(top = 16.dp),
                capitalization = KeyboardCapitalization.Words,
                focusRequester = focus,
                onDone = { if (isFilled) onNext() },
            )
        }
        ProminentButton(L("Continuer"), Modifier.padding(16.dp), enabled = isFilled, onClick = onNext)
    }
}

@Preview
@Composable
private fun FirstNamePagePreview() = PreviewSurface { FirstNamePage("Camille", {}, {}, {}) }
