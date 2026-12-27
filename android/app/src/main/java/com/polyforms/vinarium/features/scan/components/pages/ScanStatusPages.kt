package com.polyforms.vinarium.features.scan.components.pages

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.atoms.BeverageBadge
import com.polyforms.vinarium.shared.components.atoms.CellarTag
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.molecules.EmptyState
import com.polyforms.vinarium.shared.components.organisms.GrenatOrb
import com.polyforms.vinarium.shared.components.styles.Motion
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.SheetBar

/** The waiting step of a reading: the garnet orb, its message tucked into the margin under the sphere (`ScanAnalyzingPage.swift`). */
@Composable
fun ScanAnalyzingPage() = Column(Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground), Arrangement.Center, Alignment.CenterHorizontally) {
    GrenatOrb(Modifier.padding(76.dp))
    Column(Modifier.offset(y = (-17).dp), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
        Text(L("Analyse en cours"), style = Vinarium.type.title2.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.label, textAlign = TextAlign.Center)
        Text(L("Identification de l'étiquette..."), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center)
    }
}

/** Nothing was recognised on the photo, or in the words typed. */
@Composable
fun ScanNoResultPage(fromDescription: Boolean, onClose: () -> Unit) = Column(Modifier.fillMaxSize().background(Vinarium.colors.background).navigationBarsPadding()) {
    SheetBar(L("Analyse"), leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = onClose) })
    EmptyState(
        "text.magnifyingglass", if (fromDescription) L("Aucune bouteille reconnue") else L("Aucune étiquette détectée"),
        if (fromDescription) L("L'IA n'a reconnu aucune bouteille dans ce texte. Un domaine, une cuvée ou un millésime l'aident à la trouver.")
        else L("L'IA n'a rien trouvé à identifier ici. Réessaie avec une photo plus nette."),
        L("Réessayer"), onClose,
    )
}

/** The bottle is in, and where it stands. */
@Composable
fun ScanConfirmationPage(name: String, type: BeverageType, color: WineColor?, place: BottlePlace, onDone: () -> Unit) {
    val colors = Vinarium.colors
    val isStill = LocalInspectionMode.current
    val pop = remember { Animatable(if (isStill) 1f else 0.5f) }
    LaunchedEffect(Unit) { pop.animateTo(1f, Motion.spring(0.5, 0.3)) }
    Column(Modifier.fillMaxSize().background(colors.background).navigationBarsPadding().padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()), Arrangement.spacedBy(24.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
            Icon(Symbol("checkmark.circle.fill"), null, Modifier.size(96.dp).graphicsLayer {
                scaleX = pop.value
                scaleY = pop.value
                alpha = (pop.value * 2 - 1).coerceIn(0f, 1f)
            }, tint = colors.green)
            Text(L("Succès !"), style = Vinarium.type.title.copy(fontWeight = FontWeight.Bold), color = colors.label)
            Text(L("Bouteille ajoutée avec succès"), style = Vinarium.type.headline, color = colors.secondaryLabel, textAlign = TextAlign.Center)
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    BeverageBadge(type, color)
                    Text(name, style = Vinarium.type.headline, color = colors.label)
                }
                when (place) {
                    is BottlePlace.Slot -> Text(L("Position : %@", place.text), style = Vinarium.type.body, color = colors.secondaryLabel)
                    is BottlePlace.Cellar -> CellarTag(place.text)
                }
            }
        }
        ProminentButton(L("Terminé"), onClick = onDone)
    }
}

@Preview
@Composable
private fun ScanAnalyzingPagePreview() = PreviewSurface { ScanAnalyzingPage() }

@Preview
@Composable
private fun ScanNoResultPagePreview() = PreviewSurface { ScanNoResultPage(false) {} }

@Preview
@Composable
private fun ScanConfirmationPagePreview() = PreviewSurface { ScanConfirmationPage("La Grange des Pères", BeverageType.WINE, WineColor.RED, BottlePlace.Slot("A2")) {} }
