package com.polyforms.vinarium.features.cellar.components.molecules

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.L

/** How many bottles of a wine are meant, as "×6" on the home card's red, beside a name. */
@Composable
fun CellarCountTag(count: Int, modifier: Modifier = Modifier, spoken: String = L("%lld bouteilles en cave", count)) = Box(
    modifier.heightIn(min = 20.dp).background(Color(0xFFBD1837), RoundedCornerShape(6.dp))
        .background(Brush.verticalGradient(0f to Color.White.copy(alpha = 0.15f), 0.5f to Color.Transparent), RoundedCornerShape(6.dp))
        .padding(horizontal = 7.dp).clearAndSetSemantics { contentDescription = spoken },
    contentAlignment = Alignment.Center,
) { Text("×$count", fontSize = 12.5.sp, lineHeight = 15.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 1) }

@Preview(showBackground = true)
@Composable
private fun CellarCountTagPreview() = PreviewSurface { CellarCountTag(6, Modifier.padding(16.dp)) }
