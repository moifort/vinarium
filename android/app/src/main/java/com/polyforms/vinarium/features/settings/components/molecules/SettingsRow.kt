package com.polyforms.vinarium.features.settings.components.molecules

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.styles.Chevron
import com.polyforms.vinarium.shared.components.styles.FormRow
import com.polyforms.vinarium.shared.components.styles.FormSection
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** A row of the settings: a white glyph on its coloured badge, a title, and what is known of it below. */
@Composable
fun SettingsRow(
    icon: String,
    title: String,
    subtitle: String? = null,
    tint: Color = Vinarium.colors.accent,
    divider: Boolean = true,
    opensPage: Boolean = true,
    onClick: () -> Unit,
) {
    FormRow(divider = divider, onClick = onClick) {
        Box(Modifier.size(30.dp).background(tint, RoundedCornerShape(7.dp)), contentAlignment = Alignment.Center) {
            Icon(Symbol(icon), null, Modifier.size(18.dp), tint = Color.White)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = Vinarium.type.body, color = Vinarium.colors.label)
            if (subtitle != null) Text(subtitle, style = Vinarium.type.footnote, color = Vinarium.colors.secondaryLabel)
        }
        if (opensPage) Chevron()
    }
}

@Preview
@Composable
private fun SettingsRowPreview() = PreviewSurface {
    FormSection {
        SettingsRow("person.crop.circle.fill", "Profil", "camille@example.com", Vinarium.colors.blue) {}
        SettingsRow("square.grid.3x3.fill", "Caves", null, Vinarium.colors.brown, divider = false) {}
    }
}
