package com.polyforms.vinarium.shared.components.styles

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.FileDownload
import androidx.compose.material.icons.rounded.FileUpload
import androidx.compose.material.icons.rounded.GridOn
import androidx.compose.material.icons.rounded.Group
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.InstallMobile
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Kitchen
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.Liquor
import androidx.compose.material.icons.rounded.LocalBar
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.TableRows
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
    "bottle.pile" to Icons.Rounded.Liquor,
    "cabinet.fill" to Icons.Rounded.Kitchen,
    "calendar" to Icons.Rounded.CalendarToday,
    "checkmark.circle.fill" to Icons.Rounded.CheckCircle,
    "chevron.forward" to Icons.Rounded.ChevronRight,
    "chevron.left" to Icons.Rounded.ChevronLeft,
    "doc.text" to Icons.Rounded.Description,
    "doc.text.fill" to Icons.Rounded.Description,
    "envelope.fill" to Icons.Rounded.Email,
    "gearshape" to Icons.Rounded.Settings,
    "iphone" to Icons.Rounded.PhoneAndroid,
    "key.fill" to Icons.Rounded.Key,
    "magnifyingglass" to Icons.Rounded.Search,
    "minus" to Icons.Rounded.Remove,
    "person.2.fill" to Icons.Rounded.Group,
    "person.crop.circle.fill" to Icons.Rounded.AccountCircle,
    "person.fill" to Icons.Rounded.Person,
    "person.text.rectangle.fill" to Icons.Rounded.Badge,
    "plus" to Icons.Rounded.Add,
    "rectangle.portrait.and.arrow.right" to Icons.AutoMirrored.Rounded.Logout,
    "rectangle.split.1x2" to Icons.Rounded.TableRows,
    "rectangle.split.3x1" to Icons.Rounded.ViewColumn,
    "slider.horizontal.3" to Icons.Rounded.Tune,
    "sparkles" to Icons.Rounded.AutoAwesome,
    "square.and.arrow.down" to Icons.Rounded.FileDownload,
    "square.and.arrow.up" to Icons.Rounded.FileUpload,
    "square.and.arrow.up.fill" to Icons.Rounded.FileUpload,
    "square.grid.3x3" to Icons.Rounded.GridOn,
    "square.grid.3x3.fill" to Icons.Rounded.GridOn,
    "square.stack.3d.up.fill" to Icons.Rounded.Layers,
    "tab.add.fill" to Icons.Rounded.Add,
    "tab.cellar.fill" to Icons.Rounded.ViewModule,
    "tab.home.fill" to Icons.Rounded.Home,
    "tab.wines.fill" to Icons.Rounded.LocalBar,
    "thermometer.medium" to Icons.Rounded.Thermostat,
    "trash" to Icons.Rounded.DeleteOutline,
    "wifi.slash" to Icons.Rounded.WifiOff,
    "wineglass" to Icons.Rounded.WineBar,
    "wineglass.fill" to Icons.Rounded.WineBar,
    "xmark" to Icons.Rounded.Close,
    "xmark.circle.fill" to Icons.Rounded.Cancel,
)

/** `Image(systemName:)`: a symbol by its iOS name. A name nobody mapped fails at once. */
@Suppress("FunctionName")
fun Symbol(name: String): ImageVector = symbols[name] ?: error("No Android drawing for the symbol $name")
