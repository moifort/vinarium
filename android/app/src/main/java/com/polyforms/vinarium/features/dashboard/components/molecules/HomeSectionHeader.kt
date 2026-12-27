package com.polyforms.vinarium.features.dashboard.components.molecules

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable

/**
 * A home section's title, large and bold. When the section leads to a whole list, a small chevron
 * follows the title and the whole title opens it.
 */
@Composable
fun HomeSectionHeader(title: String, modifier: Modifier = Modifier, onTapped: (() -> Unit)? = null) {
    Row(
        modifier.fillMaxWidth().padding(horizontal = 22.dp)
            .then(if (onTapped == null) Modifier else Modifier.plainClickable(onClickLabel = L("Tout voir"), onClick = onTapped))
            .semantics { heading() }.padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, fontSize = 23.sp, lineHeight = 28.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.8).sp, color = Vinarium.colors.label)
        if (onTapped != null) Icon(Symbol("chevron.right"), null, Modifier.size(24.dp), tint = Vinarium.colors.secondaryLabel)
    }
}

@Preview(showBackground = true)
@Composable
private fun HomeSectionHeaderPreview() = PreviewSurface { HomeSectionHeader("Conseillés") {} }
