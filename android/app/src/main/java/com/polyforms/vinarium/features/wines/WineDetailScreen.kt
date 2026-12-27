package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.molecules.NotPortedYet
import com.polyforms.vinarium.shared.platform.ScreenBar
import com.polyforms.vinarium.shared.platform.currentNavigator

@Composable
fun WineDetailScreen(wineID: String) {
    val navigator = currentNavigator
    Column {
        ScreenBar("", leading = { ToolbarIconButton(L("Retour"), "chevron.left", onClick = navigator::pop) })
        NotPortedYet(L("Vin"))
    }
}
