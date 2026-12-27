package com.polyforms.vinarium.shared.shell

import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.tooling.preview.Preview
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.molecules.EmptyState

/** This build no longer works with the server: no way past, only to the Play Store. */
@Composable
fun UpdateRequiredView(storeURL: String) {
    val uri = LocalUriHandler.current
    EmptyState(
        "arrow.down.app",
        L("Mise à jour requise"),
        L("Cette version de Vinarium n'est plus compatible avec le serveur. La dernière version est disponible sur Google Play."),
        action = L("Mettre à jour"),
    ) {
        // A phone without Google Play nor a browser: nothing to open, and nothing to crash for.
        runCatching { uri.openUri(storeURL) }
    }
}

@Preview
@Composable
private fun UpdateRequiredViewPreview() = PreviewSurface { UpdateRequiredView("") }
