package com.polyforms.vinarium.shared.components.styles

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.GridOn
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.InstallMobile
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.LocalBar
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Thermostat
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.ViewColumn
import androidx.compose.material.icons.rounded.ViewModule
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material.icons.rounded.WineBar
import androidx.compose.ui.graphics.vector.ImageVector

/** The iOS symbol names, custom ones included, in the closest Material drawing. */
private val symbols: Map<String, ImageVector> = mapOf(
    "arrow.down.app" to Icons.Rounded.InstallMobile,
    "chevron.forward" to Icons.Rounded.ChevronRight,
    "chevron.left" to Icons.Rounded.ChevronLeft,
    "iphone" to Icons.Rounded.PhoneAndroid,
    "magnifyingglass" to Icons.Rounded.Search,
    "minus" to Icons.Rounded.Remove,
    "person.fill" to Icons.Rounded.Person,
    "plus" to Icons.Rounded.Add,
    "rectangle.split.3x1" to Icons.Rounded.ViewColumn,
    "slider.horizontal.3" to Icons.Rounded.Tune,
    "square.grid.3x3" to Icons.Rounded.GridOn,
    "square.stack.3d.up.fill" to Icons.Rounded.Layers,
    "tab.add.fill" to Icons.Rounded.Add,
    "tab.cellar.fill" to Icons.Rounded.ViewModule,
    "tab.home.fill" to Icons.Rounded.Home,
    "tab.wines.fill" to Icons.Rounded.LocalBar,
    "thermometer.medium" to Icons.Rounded.Thermostat,
    "wifi.slash" to Icons.Rounded.WifiOff,
    "wineglass.fill" to Icons.Rounded.WineBar,
    "xmark" to Icons.Rounded.Close,
)

/** `Image(systemName:)`: a symbol by its iOS name. A name nobody mapped fails at once. */
@Suppress("FunctionName")
fun Symbol(name: String): ImageVector = symbols[name] ?: error("No Android drawing for the symbol $name")
