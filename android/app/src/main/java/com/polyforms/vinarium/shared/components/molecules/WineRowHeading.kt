package com.polyforms.vinarium.shared.components.molecules

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.components.atoms.MemberBadge
import com.polyforms.vinarium.shared.components.atoms.ProducerOverline
import com.polyforms.vinarium.shared.components.atoms.StarRatingView
import com.polyforms.vinarium.shared.components.styles.Vinarium

/**
 * The top of a wine row: the producer above the name, tight against it, and the trailing marks sharing
 * the first line only, so the lines below run under them at full width.
 */
@Composable
fun WineRowHeading(producer: String?, name: @Composable () -> Unit, modifier: Modifier = Modifier, marks: @Composable RowScope.() -> Unit = {}) {
    Column(modifier.fillMaxWidth()) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { if (producer != null) ProducerOverline(producer) else name() }
            // Above a name, a mark taller than the overline overflows it, centred, rather than push the name down.
            Row(
                if (producer == null) Modifier else Modifier.height(17.dp).wrapContentHeight(unbounded = true),
                horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically, content = marks,
            )
        }
        if (producer != null) name()
    }
}

/** A row's last line, the household member who owns the bottle on a line of their own below it. */
@Composable
fun MemberTagLine(name: String?, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        content()
        if (name != null) MemberBadge(name, Modifier.padding(top = 2.dp))
    }
}

@Preview(showBackground = true)
@Composable
private fun WineRowHeadingPreview() = PreviewSurface {
    WineRowHeading("Domaine Leflaive", { Text("Les Pucelles", style = Vinarium.type.headline) }, Modifier.padding(16.dp)) { StarRatingView(4) }
}
