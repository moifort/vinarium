package com.polyforms.vinarium.shared.components.styles

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface

/**
 * The palette the app is drawn in: Apple's semantic colours, light and dark, value for value,
 * and the wine reds of iOS's `WineTint.swift`.
 */
@Immutable
data class VinariumColors(
    val isDark: Boolean,
    val background: Color,
    /** `.secondarySystemBackground`: a tile on a plain page. */
    val secondaryBackground: Color,
    val groupedBackground: Color,
    val secondaryGroupedBackground: Color,
    val tertiaryGroupedBackground: Color,
    val label: Color,
    val secondaryLabel: Color,
    val tertiaryLabel: Color,
    val quaternaryLabel: Color,
    val separator: Color,
    val fill: Color,
    val secondaryFill: Color,
    val tertiaryFill: Color,
    /** `.tint`: the system blue iOS draws its buttons, links and selected tab in. */
    val accent: Color,
    /** `Color.wineInk`: the wine red of a page's own links and small accents. */
    val wineInk: Color,
    /** `Color.wineWash`: a veil of wine under a chosen row. */
    val wineWash: Color,
    /** `Color.winePlanLit` and `Color.planSlot`: a bottle and an empty place on a cellar's plan. */
    val planLit: Color,
    val planSlot: Color,
    /** What reads on the accent. */
    val onAccent: Color,
    /** `Color.wine`: the wine red of the shapes, the same in both appearances. */
    val wine: Color,
    /** `Color.wineButton`: the fill of a wine page's main button, white written on it. */
    val wineButton: Color,
    /** `Color.scanWarning` and its ground: what needs the reader's eye before a bottle is added. */
    val scanWarning: Color,
    val scanWarningGround: Color,
    val blue: Color,
    val green: Color,
    val red: Color,
    val orange: Color,
    val yellow: Color,
    val pink: Color,
    val purple: Color,
    val indigo: Color,
    val teal: Color,
    val cyan: Color,
    val mint: Color,
    val brown: Color,
    val gray: Color,
)

val LightColors = VinariumColors(
    isDark = false,
    background = Color(0xFFFFFFFF),
    secondaryBackground = Color(0xFFF2F2F7),
    groupedBackground = Color(0xFFF2F2F7),
    secondaryGroupedBackground = Color(0xFFFFFFFF),
    tertiaryGroupedBackground = Color(0xFFF2F2F7),
    label = Color(0xFF000000),
    secondaryLabel = Color(0x993C3C43),
    tertiaryLabel = Color(0x4D3C3C43),
    quaternaryLabel = Color(0x2E3C3C43),
    separator = Color(0x4A3C3C43),
    fill = Color(0x33787880),
    secondaryFill = Color(0x29787880),
    tertiaryFill = Color(0x1F767680),
    accent = Color(0xFF0088FF),
    wineInk = Color(0xFF8B2442),
    wineWash = Color(0x12912344),
    planLit = Color(0xFF8B2442),
    planSlot = Color(0x24000000),
    onAccent = Color(0xFFFFFFFF),
    wine = Color(0xFF8B2442),
    wineButton = Color(0xFF84223E),
    scanWarning = Color(0xFF995011),
    scanWarningGround = Color(0xFFFFF4E5),
    blue = Color(0xFF0088FF),
    green = Color(0xFF34C759),
    red = Color(0xFFFF383C),
    orange = Color(0xFFFF8D28),
    yellow = Color(0xFFFFCC00),
    pink = Color(0xFFFF2D55),
    purple = Color(0xFFCB30E0),
    indigo = Color(0xFF6155F5),
    teal = Color(0xFF00C3D0),
    cyan = Color(0xFF00C0E8),
    mint = Color(0xFF00C8B3),
    brown = Color(0xFFAC7F5E),
    gray = Color(0xFF8E8E93),
)

val DarkColors = VinariumColors(
    isDark = true,
    background = Color(0xFF000000),
    secondaryBackground = Color(0xFF1C1C1E),
    groupedBackground = Color(0xFF000000),
    secondaryGroupedBackground = Color(0xFF1C1C1E),
    tertiaryGroupedBackground = Color(0xFF2C2C2E),
    label = Color(0xFFFFFFFF),
    secondaryLabel = Color(0x99EBEBF5),
    tertiaryLabel = Color(0x4DEBEBF5),
    quaternaryLabel = Color(0x29EBEBF5),
    separator = Color(0x99545458),
    fill = Color(0x5C787880),
    secondaryFill = Color(0x52787880),
    tertiaryFill = Color(0x3D767680),
    accent = Color(0xFF0091FF),
    wineInk = Color(0xFFD95674),
    wineWash = Color(0x3D8B2442),
    planLit = Color(0xFFD2D0D5),
    planSlot = Color(0x4DFFFFFF),
    onAccent = Color(0xFFFFFFFF),
    wine = Color(0xFF8B2442),
    wineButton = Color(0xFF84223E),
    scanWarning = Color(0xFFFFB96F),
    scanWarningGround = Color(0xFF372617),
    blue = Color(0xFF0091FF),
    green = Color(0xFF30D158),
    red = Color(0xFFFF4245),
    orange = Color(0xFFFF9230),
    yellow = Color(0xFFFFD600),
    pink = Color(0xFFFF375F),
    purple = Color(0xFFDB34F2),
    indigo = Color(0xFF6D7CFF),
    teal = Color(0xFF00D2E0),
    cyan = Color(0xFF3CD3FE),
    mint = Color(0xFF00DAC3),
    brown = Color(0xFFB78A66),
    gray = Color(0xFF8E8E93),
)

/** Apple's text styles at the default Dynamic Type size, in their own point sizes. */
@Immutable
data class VinariumType(
    val largeTitle: TextStyle = TextStyle(fontSize = 34.sp, lineHeight = 41.sp, fontWeight = FontWeight.Bold),
    val title: TextStyle = TextStyle(fontSize = 28.sp, lineHeight = 34.sp, fontWeight = FontWeight.Bold),
    val title2: TextStyle = TextStyle(fontSize = 22.sp, lineHeight = 28.sp, fontWeight = FontWeight.Bold),
    val title3: TextStyle = TextStyle(fontSize = 20.sp, lineHeight = 25.sp, fontWeight = FontWeight.SemiBold),
    val headline: TextStyle = TextStyle(fontSize = 17.sp, lineHeight = 22.sp, fontWeight = FontWeight.SemiBold),
    val body: TextStyle = TextStyle(fontSize = 17.sp, lineHeight = 22.sp),
    val callout: TextStyle = TextStyle(fontSize = 16.sp, lineHeight = 21.sp),
    val subheadline: TextStyle = TextStyle(fontSize = 15.sp, lineHeight = 20.sp),
    val footnote: TextStyle = TextStyle(fontSize = 13.sp, lineHeight = 18.sp),
    val caption: TextStyle = TextStyle(fontSize = 12.sp, lineHeight = 16.sp),
    val caption2: TextStyle = TextStyle(fontSize = 11.sp, lineHeight = 13.sp),
)

val LocalVinariumColors = staticCompositionLocalOf { LightColors }
val LocalVinariumType = staticCompositionLocalOf { VinariumType() }

object Vinarium {
    val colors: VinariumColors
        @Composable @ReadOnlyComposable get() = LocalVinariumColors.current
    val type: VinariumType
        @Composable @ReadOnlyComposable get() = LocalVinariumType.current
}

private fun materialScheme(colors: VinariumColors): ColorScheme {
    val base = if (colors.isDark) darkColorScheme() else lightColorScheme()
    return base.copy(
        primary = colors.accent,
        onPrimary = colors.onAccent,
        background = colors.groupedBackground,
        onBackground = colors.label,
        surface = colors.secondaryGroupedBackground,
        onSurface = colors.label,
        surfaceVariant = colors.tertiaryGroupedBackground,
        onSurfaceVariant = colors.secondaryLabel,
        surfaceContainer = colors.secondaryGroupedBackground,
        surfaceContainerHigh = colors.secondaryGroupedBackground,
        surfaceContainerHighest = colors.tertiaryGroupedBackground,
        surfaceContainerLow = colors.secondaryGroupedBackground,
        error = colors.red,
        outline = colors.separator,
        outlineVariant = colors.separator,
    )
}

@Composable
fun VinariumTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    val colors = if (dark) DarkColors else LightColors
    CompositionLocalProvider(LocalVinariumColors provides colors, LocalVinariumType provides VinariumType()) {
        MaterialTheme(colorScheme = materialScheme(colors), content = content)
    }
}

@Preview(showBackground = true)
@Composable
private fun VinariumThemePreview() = PreviewSurface {
    Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        with(Vinarium.colors) { listOf(accent, blue, green, red, orange, yellow, pink, purple, gray) }.forEach {
            androidx.compose.material3.Surface(color = it) {
                androidx.compose.foundation.layout.Spacer(Modifier.padding(12.dp))
            }
        }
    }
}
