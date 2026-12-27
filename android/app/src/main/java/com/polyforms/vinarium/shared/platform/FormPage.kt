package com.polyforms.vinarium.shared.platform

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import kotlinx.coroutines.launch

/** How a page is left: back to the one under it, or closed when it opened over the app. */
enum class PageExit(val symbol: String) {
    BACK("chevron.left"), CLOSE("xmark");

    val label: String get() = if (this == BACK) L("Retour") else L("Fermer")
}

/** A `Form` under its inline bar: sections spaced on the grouped ground, scrolled clear of the keyboard. */
@Composable
fun FormPage(
    title: String,
    onExit: () -> Unit,
    exit: PageExit = PageExit.BACK,
    /** `.pullToRefresh`: the ring holds until it returns. */
    onRefresh: (suspend () -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(Modifier.fillMaxSize().imePadding()) {
        ScreenBar(title, leading = { ToolbarIconButton(exit.label, exit.symbol, onClick = onExit) })
        Refreshable(onRefresh, Modifier.weight(1f)) {
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(24.dp),
                content = content,
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Refreshable(onRefresh: (suspend () -> Unit)?, modifier: Modifier, content: @Composable () -> Unit) {
    if (onRefresh == null) {
        Box(modifier) { content() }
        return
    }
    val scope = rememberCoroutineScope()
    var isRefreshing by remember { mutableStateOf(false) }
    PullToRefreshBox(
        isRefreshing,
        {
            isRefreshing = true
            scope.launch {
                try {
                    onRefresh()
                } finally {
                    isRefreshing = false
                }
            }
        },
        modifier,
    ) { content() }
}

@Preview
@Composable
private fun FormPagePreview() = PreviewSurface {
    FormPage("Profil", {}) { FormSection("Compte") { FormRow(divider = false) { Text("Prénom") } } }
}
