package com.polyforms.vinarium.features.auth.components.pages

import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.R
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The sign-in as `LoginView.swift` lays it out, with Google's button where iOS has Apple's. */
@Composable
fun LoginPage(isSigningIn: Boolean, error: String?, onSignIn: () -> Unit) {
    val colors = Vinarium.colors
    Column(
        Modifier.fillMaxSize().navigationBarsPadding().padding(horizontal = 32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Spacer(Modifier.weight(1f))
        Image(
            painterResource(if (colors.isDark) R.drawable.brand_glass_dark else R.drawable.brand_glass),
            null,
            Modifier.padding(bottom = 16.dp).height(100.dp),
        )
        Text("Vinarium", style = Vinarium.type.largeTitle, color = colors.label)
        Text(
            L("Connecte-toi pour accéder à ta cave."),
            Modifier.padding(top = 12.dp),
            style = Vinarium.type.subheadline,
            color = colors.secondaryLabel,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.weight(1f))
        Column(verticalArrangement = Arrangement.spacedBy(12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Button(
                onSignIn,
                Modifier.fillMaxWidth().height(50.dp),
                enabled = !isSigningIn,
                shape = RoundedCornerShape(8.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = colors.label,
                    contentColor = colors.background,
                    disabledContainerColor = colors.label,
                    disabledContentColor = colors.background,
                ),
            ) {
                if (isSigningIn) {
                    CircularProgressIndicator(Modifier.size(20.dp), color = colors.background, strokeWidth = 2.dp)
                } else {
                    Text(L("Continuer avec Google"), style = Vinarium.type.headline)
                }
            }
            if (error != null) Text(error, style = Vinarium.type.footnote, color = colors.red, textAlign = TextAlign.Center)
        }
        Spacer(Modifier.height(40.dp))
    }
}

@Preview
@Composable
private fun LoginPagePreview() = PreviewSurface { LoginPage(isSigningIn = false, error = null) {} }

@Preview
@Composable
private fun LoginPageErrorPreview() = PreviewSurface(dark = true) { LoginPage(isSigningIn = true, error = "Erreur") {} }
