package com.polyforms.vinarium.shared.components.styles

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.InstallMobile
import androidx.compose.material.icons.rounded.LocalBar
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.ViewModule
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.ui.graphics.vector.ImageVector

/** The iOS symbol names, custom ones included, in the closest Material drawing. */
private val symbols: Map<String, ImageVector> = mapOf(
    "arrow.down.app" to Icons.Rounded.InstallMobile,
    "iphone" to Icons.Rounded.PhoneAndroid,
    "tab.add.fill" to Icons.Rounded.Add,
    "tab.cellar.fill" to Icons.Rounded.ViewModule,
    "tab.home.fill" to Icons.Rounded.Home,
    "tab.wines.fill" to Icons.Rounded.LocalBar,
    "wifi.slash" to Icons.Rounded.WifiOff,
)

/** `Image(systemName:)`: a symbol by its iOS name. A name nobody mapped fails at once. */
@Suppress("FunctionName")
fun Symbol(name: String): ImageVector = symbols[name] ?: error("No Android drawing for the symbol $name")
