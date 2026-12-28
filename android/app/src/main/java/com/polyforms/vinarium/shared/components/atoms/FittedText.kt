package com.polyforms.vinarium.shared.components.atoms

import androidx.compose.foundation.layout.width
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface

/** One line that shrinks to its room, down to [least] of its size: `.lineLimit(1).minimumScaleFactor(least)`. */
@Composable
fun FittedText(text: String, style: TextStyle, modifier: Modifier = Modifier, least: Float = 0.7f) = BasicText(
    text, modifier, style, maxLines = 1, overflow = TextOverflow.Ellipsis,
    autoSize = TextAutoSize.StepBased(minFontSize = style.fontSize * least, maxFontSize = style.fontSize, stepSize = 0.5.sp),
)

@Preview(showBackground = true)
@Composable
private fun FittedTextPreview() = PreviewSurface { FittedText("Vendanges tardives", TextStyle(fontSize = 17.sp), Modifier.width(110.dp)) }
