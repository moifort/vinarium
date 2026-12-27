package com.polyforms.vinarium.features.scan.components.organisms

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium

/** The way to the scan from an empty page: the label's colour whole, so it is what the page asks for. */
@Composable
fun ScanLabelButton(modifier: Modifier = Modifier, onTap: () -> Unit) {
    val ink = Vinarium.colors.background
    Row(
        modifier.fillMaxWidth().height(52.dp).clip(CircleShape).background(Vinarium.colors.label).clickable(role = Role.Button, onClick = onTap),
        Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        Icon(Symbol("tab.scan.fill"), null, Modifier.size(22.dp), tint = ink)
        Text(L("Scanner une étiquette"), style = Vinarium.type.headline, color = ink)
    }
}

@Preview(showBackground = true)
@Composable
private fun ScanLabelButtonPreview() = PreviewSurface { ScanLabelButton(Modifier.padding(32.dp)) {} }
