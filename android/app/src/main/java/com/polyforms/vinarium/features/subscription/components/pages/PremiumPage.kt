package com.polyforms.vinarium.features.subscription.components.pages

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.subscription.PremiumOffer
import com.polyforms.vinarium.features.subscription.PremiumTrigger
import com.polyforms.vinarium.features.subscription.SubscriptionLinks
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.TextLink
import com.polyforms.vinarium.shared.components.styles.Vinarium
import java.text.NumberFormat

/** The offer, with the prices of the store. */
@Composable
fun PremiumPage(
    trigger: PremiumTrigger,
    offers: List<PremiumOffer>,
    savings: Double?,
    isLoading: Boolean,
    isPurchasing: Boolean,
    onBuy: (PremiumOffer) -> Unit,
    onRestore: () -> Unit,
) {
    val colors = Vinarium.colors
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp, vertical = 24.dp),
        verticalArrangement = Arrangement.spacedBy(28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(Symbol("sparkles"), null, Modifier.size(48.dp), tint = colors.accent)
            Text(trigger.title, Modifier.semantics { heading() }, style = Vinarium.type.title2, color = colors.label, textAlign = TextAlign.Center)
            Text(trigger.message, style = Vinarium.type.subheadline, color = colors.secondaryLabel, textAlign = TextAlign.Center)
        }
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Benefit("camera.viewfinder", L("Scans illimités"))
            Benefit("square.stack.3d.up", L("Plusieurs caves, avec ou sans emplacements"))
            Benefit("eurosign.circle", L("Données supplémentaires sur la bouteille : estimation du prix, période de garde, région"))
            Benefit("heart", L("Soutenez l’application pour qu’elle puisse s’autofinancer"))
        }
        when {
            offers.isNotEmpty() -> Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                offers.forEach { offer -> OfferButton(offer, savings.takeIf { offer.isYearly }, !isPurchasing) { onBuy(offer) } }
            }
            isLoading -> Box(Modifier.height(120.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = colors.secondaryLabel) }
            else -> Text(L("Les offres ne sont pas disponibles pour le moment."), style = Vinarium.type.footnote, color = colors.secondaryLabel, textAlign = TextAlign.Center)
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            TextLink(L("Restaurer mes achats"), style = Vinarium.type.footnote, enabled = !isPurchasing && !isLoading, onClick = onRestore)
            Text(
                L("L’abonnement se renouvelle automatiquement sauf résiliation au moins 24 heures avant la fin de la période en cours. La gestion et la résiliation se font dans les abonnements de Google Play."),
                style = Vinarium.type.caption2,
                color = colors.secondaryLabel,
                textAlign = TextAlign.Center,
            )
            LegalLinks(Vinarium.type.caption2)
        }
    }
}

@Composable
private fun Benefit(symbol: String, text: String) = Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
    Box(Modifier.width(26.dp), contentAlignment = Alignment.Center) { Icon(Symbol(symbol), null, Modifier.size(20.dp), tint = Vinarium.colors.accent) }
    Text(text, style = Vinarium.type.subheadline, color = Vinarium.colors.label)
}

@Composable
private fun OfferButton(offer: PremiumOffer, savings: Double?, enabled: Boolean, onBuy: () -> Unit) {
    val colors = Vinarium.colors
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(colors.fill).clickable(enabled, role = Role.Button, onClick = onBuy)
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text(offer.name, style = Vinarium.type.headline, color = colors.label)
        savings?.let { SavingsTag(it) }
        Spacer(Modifier.weight(1f))
        Text(offer.pricePerPeriod(), style = Vinarium.type.headline, color = colors.label)
    }
}

/** "34,99 € / an". */
internal fun PremiumOffer.pricePerPeriod(): String = if (isYearly) L("%@ / an", displayPrice) else L("%@ / mois", displayPrice)

/** The saving as a tinted capsule, "-42 %". */
@Composable
internal fun SavingsTag(savings: Double) = Text(
    "-" + NumberFormat.getPercentInstance().format(savings),
    Modifier.background(Vinarium.colors.accent, CircleShape).padding(horizontal = 7.dp, vertical = 3.dp),
    style = Vinarium.type.caption2.copy(fontWeight = FontWeight.Bold),
    color = Vinarium.colors.onAccent,
)

/** The two pages a paywall must link to. */
@Composable
internal fun LegalLinks(style: TextStyle) {
    val browser = LocalUriHandler.current
    Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        TextLink(L("Conditions d’utilisation"), style = style) { browser.openUri(SubscriptionLinks.TERMS) }
        TextLink(L("Confidentialité"), style = style) { browser.openUri(SubscriptionLinks.PRIVACY) }
    }
}

@Preview
@Composable
private fun PremiumPagePreview() = PreviewSurface { PremiumPage(PremiumTrigger.DISCOVER, PremiumOffer.preview, 0.37, false, false, {}, {}) }
