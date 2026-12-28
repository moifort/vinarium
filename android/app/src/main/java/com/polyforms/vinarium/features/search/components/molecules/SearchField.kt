package com.polyforms.vinarium.features.search.components.molecules

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.glass
import com.polyforms.vinarium.shared.components.styles.plainClickable

/** The system's search field: a magnifier, the text, and a cross that empties it. */
@Composable
fun SearchField(text: String, prompt: String, modifier: Modifier = Modifier, focus: FocusRequester? = null, onText: (String) -> Unit) = Row(
    modifier.fillMaxWidth().height(48.dp).glass().padding(horizontal = 14.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
) {
    val colors = Vinarium.colors
    val keyboard = LocalSoftwareKeyboardController.current
    Icon(Symbol("magnifyingglass"), null, Modifier.size(22.dp), tint = colors.secondaryLabel)
    BasicTextField(
        text, onText, Modifier.weight(1f).then(if (focus != null) Modifier.focusRequester(focus) else Modifier).semantics { contentDescription = prompt },
        textStyle = Vinarium.type.body.copy(color = colors.label), singleLine = true, cursorBrush = SolidColor(colors.accent),
        keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Search), keyboardActions = KeyboardActions { keyboard?.hide() },
    ) { inner ->
        Box(contentAlignment = Alignment.CenterStart) {
            if (text.isEmpty()) Text(prompt, Modifier.clearAndSetSemantics {}, style = Vinarium.type.body, color = colors.tertiaryLabel, maxLines = 1, overflow = TextOverflow.Ellipsis)
            inner()
        }
    }
    if (text.isNotEmpty()) Icon(Symbol("xmark.circle.fill"), L("Effacer"), Modifier.size(22.dp).plainClickable { onText("") }, tint = colors.secondaryLabel)
}

@Preview(showBackground = true)
@Composable
private fun SearchFieldPreview() = PreviewSurface { SearchField("", "Vin, producteur, personne…", Modifier.padding(16.dp)) {} }
