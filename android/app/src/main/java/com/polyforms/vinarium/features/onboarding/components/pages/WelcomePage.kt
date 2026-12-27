package com.polyforms.vinarium.features.onboarding.components.pages

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.BrandLogo
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.Vinarium

@Composable
fun WelcomePage(onNext: () -> Unit) {
    Column(Modifier.fillMaxSize().safeDrawingPadding().padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp, Alignment.CenterVertically),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            BrandLogo(Modifier.padding(bottom = 12.dp))
            Text(
                L("Bienvenue dans Vinarium"),
                Modifier.semantics { heading() },
                style = Vinarium.type.largeTitle,
                color = Vinarium.colors.label,
                textAlign = TextAlign.Center,
            )
            Text(
                L("Configurons votre cave en quelques étapes : votre prénom et les dimensions de votre cave."),
                style = Vinarium.type.body,
                color = Vinarium.colors.secondaryLabel,
                textAlign = TextAlign.Center,
            )
        }
        ProminentButton(L("Commencer"), onClick = onNext)
    }
}

@Preview
@Composable
private fun WelcomePagePreview() = PreviewSurface { WelcomePage {} }
