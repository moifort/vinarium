package com.polyforms.vinarium.shared.platform

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * `.sheet`: `sheet` rises over the whole of `content`, tab bar included, and Back closes it. Drawn in
 * the same window, so a navigation stack inside it keeps its own Back.
 */
@Composable
fun SheetHost(isPresented: Boolean, onDismiss: () -> Unit, sheet: @Composable () -> Unit, content: @Composable BoxScope.() -> Unit) {
    val isOnScreen = LocalOnScreen.current
    val focus = LocalFocusManager.current
    LaunchedEffect(isPresented) { if (isPresented) focus.clearFocus() }
    Box(Modifier.fillMaxSize()) {
        // Covered, the screen leaves the accessibility tree, as it left the eye.
        Box(Modifier.fillMaxSize().then(if (isPresented) Modifier.clearAndSetSemantics { hideFromAccessibility() } else Modifier)) {
            CompositionLocalProvider(LocalOnScreen provides (isOnScreen && !isPresented)) { content() }
        }
        AnimatedVisibility(isPresented, enter = slideInVertically { it }, exit = slideOutVertically { it }) {
            BackHandler(enabled = isPresented && isOnScreen, onBack = onDismiss)
            Box(
                Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground)
                    // No tap goes through to the screen below, nor to a sheet on its way out.
                    .pointerInput(isPresented) {
                        awaitPointerEventScope {
                            while (true) {
                                if (isPresented) awaitPointerEvent() else awaitPointerEvent(PointerEventPass.Initial).changes.forEach { it.consume() }
                            }
                        }
                    },
            ) { CompositionLocalProvider(LocalOnScreen provides (isOnScreen && isPresented)) { sheet() } }
        }
    }
}

/** `.alert` with its OK alone. */
@Composable
fun MessageAlert(title: String, message: String?, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        confirmButton = { TextButton(onDismiss) { Text(L("OK")) } },
        title = { Text(title, style = Vinarium.type.title3) },
        text = message?.let { { Text(it, style = Vinarium.type.subheadline) } },
    )
}

/** `.confirmationDialog`: one irreversible action in red, and the way out. */
@Composable
fun ConfirmationAlert(title: String, message: String?, confirm: String, onConfirm: () -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            TextButton({
                onDismiss()
                onConfirm()
            }) { Text(confirm, color = Vinarium.colors.red) }
        },
        dismissButton = { TextButton(onDismiss) { Text(L("Annuler")) } },
        title = { Text(title, style = Vinarium.type.title3) },
        text = message?.let { { Text(it, style = Vinarium.type.subheadline) } },
    )
}

@Preview
@Composable
private fun SheetHostPreview() = PreviewSurface {
    SheetHost(isPresented = true, onDismiss = {}, sheet = { Text("Réglages", Modifier.padding(40.dp)) }) { Text("Accueil") }
}
