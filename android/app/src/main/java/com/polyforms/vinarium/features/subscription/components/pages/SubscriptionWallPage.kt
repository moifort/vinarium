package com.polyforms.vinarium.features.subscription.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.subscription.PremiumOffer
import com.polyforms.vinarium.features.subscription.components.organisms.WelcomeGlass
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.BorderedButton
import com.polyforms.vinarium.shared.components.styles.ProminentButton
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.TextLink
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.VinariumDivider

/** Whether the free month may still be started, or was used. */
enum class WallKind { TRIAL, LAPSED }

sealed interface WallAction {
    data class Buy(val id: String) : WallAction
    data object Restore : WallAction
    data object Retry : WallAction
    data object Browse : WallAction
    data object Export : WallAction
    data object Account : WallAction
}

private val card = RoundedCornerShape(16.dp)

/**
 * What stands in for the app while the account holds no plan: the free month to start, or the offer
 * to come back, with the cellar still open to look at and to export. Leaving the account stays one
 * tap away.
 */
@Composable
fun SubscriptionWallPage(
    kind: WallKind,
    /** The yearly plan first. Empty while loading or unreachable. */
    offers: List<PremiumOffer>,
    savings: Double?,
    keepsCellar: Boolean = false,
    isRevealed: Boolean = true,
    isLoading: Boolean = false,
    isPurchasing: Boolean = false,
    onAction: (WallAction) -> Unit,
) {
    val yearly = offers.firstOrNull { it.isYearly }
    var chosen by remember { mutableStateOf<String?>(null) }
    val selected = offers.firstOrNull { it.id == chosen } ?: yearly ?: offers.firstOrNull()
    Column(Modifier.fillMaxSize().background(Vinarium.colors.groupedBackground)) {
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).statusBarsPadding()
                .then(if (offers.isEmpty()) Modifier.navigationBarsPadding() else Modifier)
                .padding(horizontal = 20.dp, vertical = 24.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            WallHeader(kind, isRevealed)
            WallPromise()
            when {
                offers.isEmpty() -> UnavailableOffers(isLoading) { onAction(WallAction.Retry) }
                kind == WallKind.TRIAL && yearly != null -> TrialCard(yearly)
                else -> Column(Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    offers.forEach { offer -> PlanRow(offer, savings.takeIf { offer.isYearly }, offer == selected) { chosen = offer.id } }
                }
            }
            if (kind == WallKind.LAPSED || keepsCellar) {
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    BorderedButton(L("Consulter la cave"), Modifier.weight(1f).testTag("wall-browse")) { onAction(WallAction.Browse) }
                    BorderedButton(L("Exporter"), Modifier.weight(1f).testTag("wall-export")) { onAction(WallAction.Export) }
                }
            }
            WallLegal(isPurchasing, onAction)
        }
        if (selected != null) {
            val bought = if (kind == WallKind.TRIAL && yearly != null) yearly else selected
            Column(
                Modifier.fillMaxWidth().background(Vinarium.colors.background).navigationBarsPadding().padding(horizontal = 20.dp, vertical = 12.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                ProminentButton(
                    if (kind == WallKind.TRIAL) L("Commencer le mois offert") else L("S’abonner"),
                    Modifier.testTag("wall-subscribe"),
                    isBusy = isPurchasing,
                ) { onAction(WallAction.Buy(bought.id)) }
                offers.firstOrNull { !it.isYearly }?.takeIf { kind == WallKind.TRIAL }?.let { monthly ->
                    TextLink(L("Ou %@ par mois, sans essai", monthly.displayPrice), style = Vinarium.type.subheadline, enabled = !isPurchasing) {
                        onAction(WallAction.Buy(monthly.id))
                    }
                }
            }
        }
    }
}

@Composable
private fun WallHeader(kind: WallKind, isRevealed: Boolean) = Column(
    Modifier.fillMaxWidth(),
    verticalArrangement = Arrangement.spacedBy(12.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    WelcomeGlass(isRevealed)
    Text(
        if (kind == WallKind.TRIAL) L("Un mois offert") else L("La cave est toujours là"),
        Modifier.semantics { heading() },
        style = Vinarium.type.title,
        color = Vinarium.colors.label,
        textAlign = TextAlign.Center,
    )
    Text(
        if (kind == WallKind.TRIAL) {
            L("Vinarium s’utilise avec un abonnement. Le premier mois est offert, et rien n’est prélevé en cas de résiliation avant sa fin.")
        } else {
            L("Les vins, les emplacements et les notes sont gardés. Un abonnement permet de les compléter à nouveau.")
        },
        style = Vinarium.type.subheadline,
        color = Vinarium.colors.secondaryLabel,
        textAlign = TextAlign.Center,
    )
}

@Composable
private fun WallPromise() = Column(Modifier.clip(card).background(Vinarium.colors.secondaryGroupedBackground)) {
    PromiseRow("camera.viewfinder", L("Scan multi-bouteilles"), L("Jusqu’à 24 bouteilles sur une seule photo, et chaque fiche se remplit."))
    VinariumDivider(Modifier.padding(start = 56.dp))
    PromiseRow("square.stack.3d.up", L("Multi-cave, même très grande"), L("Jusqu’à 10 caves de 2 600 emplacements, avec la place de chaque bouteille."))
    VinariumDivider(Modifier.padding(start = 56.dp))
    PromiseRow("calendar.badge.clock", L("Prix et période de garde"), L("Une estimation du prix et les années où ouvrir la bouteille."))
    VinariumDivider(Modifier.padding(start = 56.dp))
    PromiseRow("person.2", L("Un abonnement pour le foyer"), L("Les personnes qui partagent la cave en profitent, sans payer en plus."))
}

@Composable
private fun PromiseRow(symbol: String, title: String, detail: String) = Row(
    Modifier.fillMaxWidth().padding(12.dp).semantics(mergeDescendants = true) {},
    horizontalArrangement = Arrangement.spacedBy(12.dp),
) {
    Box(Modifier.width(32.dp), contentAlignment = Alignment.Center) { Icon(Symbol(symbol), null, Modifier.size(24.dp), tint = Vinarium.colors.accent) }
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(title, style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.label)
        Text(detail, style = Vinarium.type.footnote, color = Vinarium.colors.secondaryLabel)
    }
}

/** What is billed once the month is over reads as large as the free month itself. */
@Composable
private fun TrialCard(yearly: PremiumOffer) = Column(
    Modifier.fillMaxWidth().clip(card).background(Vinarium.colors.secondaryGroupedBackground).padding(16.dp),
    verticalArrangement = Arrangement.spacedBy(4.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    Text(L("1 mois offert, puis %@ par an", yearly.displayPrice), style = Vinarium.type.headline, color = Vinarium.colors.label, textAlign = TextAlign.Center)
    yearly.perMonth?.let { Text(L("soit %@ par mois", it), style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel) }
}

@Composable
private fun PlanRow(offer: PremiumOffer, savings: Double?, isSelected: Boolean, onSelect: () -> Unit) {
    val colors = Vinarium.colors
    Row(
        Modifier.fillMaxWidth().clip(card).background(colors.secondaryGroupedBackground)
            .then(if (isSelected) Modifier.border(2.dp, colors.accent, card) else Modifier)
            .selectable(isSelected, role = Role.RadioButton, onClick = onSelect).padding(16.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Symbol(if (isSelected) "checkmark.circle.fill" else "circle"), null, Modifier.size(20.dp), tint = if (isSelected) colors.accent else colors.tertiaryLabel)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(offer.name, style = Vinarium.type.headline, color = colors.label)
            if (offer.perMonth != null || savings != null) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    offer.perMonth?.let { Text(L("soit %@ par mois", it), style = Vinarium.type.caption, color = colors.secondaryLabel) }
                    savings?.let { SavingsTag(it) }
                }
            }
        }
        Text(offer.pricePerPeriod(), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.SemiBold), color = colors.label)
    }
}

@Composable
private fun UnavailableOffers(isLoading: Boolean, onRetry: () -> Unit) = Column(
    Modifier.fillMaxWidth(),
    verticalArrangement = Arrangement.spacedBy(12.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    Text(L("Les offres ne sont pas disponibles pour le moment."), style = Vinarium.type.footnote, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center)
    BorderedButton(L("Réessayer"), enabled = !isLoading, onClick = onRetry)
}

@Composable
private fun WallLegal(isPurchasing: Boolean, onAction: (WallAction) -> Unit) = Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
    Text(
        L("L’abonnement se renouvelle automatiquement sauf résiliation au moins 24 heures avant la fin de la période en cours. La gestion et la résiliation se font dans les abonnements de Google Play."),
        style = Vinarium.type.caption,
        color = Vinarium.colors.secondaryLabel,
        textAlign = TextAlign.Center,
    )
    LegalLinks(Vinarium.type.caption)
    Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        TextLink(L("Restaurer mes achats"), style = Vinarium.type.caption, enabled = !isPurchasing) { onAction(WallAction.Restore) }
        TextLink(L("Mon compte"), Modifier.testTag("wall-account"), style = Vinarium.type.caption) { onAction(WallAction.Account) }
    }
}

@Preview
@Composable
private fun SubscriptionWallPagePreview() = PreviewSurface { SubscriptionWallPage(WallKind.TRIAL, PremiumOffer.preview, 0.42, onAction = {}) }
