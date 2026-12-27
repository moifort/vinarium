package com.polyforms.vinarium.shared.components.molecules

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** `LabeledContent` with its icon: a title, and its value in grey at the end. A null value is still loading. */
@Composable
fun LabeledInfoRow(title: String, value: String?, icon: String, divider: Boolean = true) {
    val colors = Vinarium.colors
    FormRow(Modifier.semantics(mergeDescendants = true) {}, divider) {
        Icon(Symbol(icon), null, Modifier.size(22.dp), tint = colors.secondaryLabel)
        Text(title, style = Vinarium.type.body, color = colors.label)
        if (value == null) {
            Spacer(Modifier.weight(1f))
            CircularProgressIndicator(Modifier.size(18.dp), color = colors.secondaryLabel, strokeWidth = 2.dp)
        } else {
            Text(value, Modifier.weight(1f), style = Vinarium.type.body, color = colors.secondaryLabel, textAlign = TextAlign.End)
        }
    }
}

@Preview
@Composable
private fun LabeledInfoRowPreview() = PreviewSurface {
    FormSection {
        LabeledInfoRow("Prénom", null, "person.fill")
        LabeledInfoRow("Email", "camille@example.com", "envelope.fill", divider = false)
    }
}
