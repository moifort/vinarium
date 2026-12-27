package com.polyforms.vinarium.shared.shell

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.Image
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.colorResource
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.R

/**
 * What covers the app while the launch query is out: the brand glass on the launch screen's
 * charcoal. The wine's moving surface and the label of `LaunchCurtain.swift` are still to be ported.
 */
@Composable
fun LaunchCurtain() {
    Box(Modifier.fillMaxSize().background(colorResource(R.color.launch_background)), contentAlignment = Alignment.Center) {
        Image(painterResource(R.drawable.brand_glass_dark), "Vinarium", Modifier.height(140.dp))
    }
}

@Preview
@Composable
private fun LaunchCurtainPreview() = PreviewSurface { LaunchCurtain() }
