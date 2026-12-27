package com.polyforms.vinarium

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.polyforms.vinarium.features.auth.components.pages.LoginPage
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.onboarding.cellarPresets
import com.polyforms.vinarium.features.onboarding.components.pages.DimensionsPage
import com.polyforms.vinarium.features.onboarding.components.pages.FirstNamePage
import com.polyforms.vinarium.features.onboarding.components.pages.PresetChoicePage
import com.polyforms.vinarium.features.onboarding.components.pages.SummaryPage
import com.polyforms.vinarium.features.onboarding.components.pages.WelcomePage
import com.polyforms.vinarium.features.settings.Account
import com.polyforms.vinarium.features.settings.ChangelogVersion
import com.polyforms.vinarium.features.settings.components.pages.CellarSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.CellarsSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.ChangelogDetailPage
import com.polyforms.vinarium.features.settings.components.pages.ChangelogListPage
import com.polyforms.vinarium.features.settings.components.pages.FeedbackPage
import com.polyforms.vinarium.features.settings.components.pages.ImportExportPage
import com.polyforms.vinarium.features.settings.components.pages.ProfileSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.SettingsHomePage
import com.polyforms.vinarium.features.subscription.PremiumOffer
import com.polyforms.vinarium.features.subscription.PremiumTrigger
import com.polyforms.vinarium.features.subscription.components.pages.PremiumPage
import com.polyforms.vinarium.features.subscription.components.pages.SubscriptionWallPage
import com.polyforms.vinarium.features.subscription.components.pages.WallKind
import com.polyforms.vinarium.features.wines.WineGroup
import com.polyforms.vinarium.features.wines.WineListFilters
import com.polyforms.vinarium.features.wines.WinesShowcase
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.pages.WineListPage
import com.polyforms.vinarium.features.wines.components.pages.WinesPage
import com.polyforms.vinarium.shared.FeedbackKind
import com.polyforms.vinarium.shared.components.organisms.SpinningBottle
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.shell.LaunchCurtain
import com.polyforms.vinarium.shared.shell.UpdateRequiredView
import java.time.Instant

/** The pages a debug build opens by name, drawn from fixtures: a capture never waits on a sign-in. */
@Composable
fun DebugPreviews(name: String) {
    Box(Modifier.fillMaxSize().background(if (name.startsWith("onboarding") || name.startsWith("settings")) Vinarium.colors.groupedBackground else Vinarium.colors.background)) {
        when (name) {
            "login" -> LoginPage(isSigningIn = false, error = null, onSignIn = {})
            "curtain" -> LaunchCurtain()
            "update" -> UpdateRequiredView(storeURL = "")
            "onboarding-welcome" -> WelcomePage {}
            "onboarding-name" -> FirstNamePage("Camille", {}, {}, {})
            "onboarding-preset" -> PresetChoicePage(cellarPresets, {}, {})
            "onboarding-dimensions" -> DimensionsPage(12, 6, 2, {}, {}, {}, {}, {})
            "onboarding-summary" -> SummaryPage("Camille", 12, 6, 2, isSubmitting = false, {}, {})
            "settings" -> SettingsHomePage("Camille Martin", 3, 2, "v1.0 (1)", true, {}, {})
            "settings-profile" -> ProfileSettingsPage(Account("a1b2c3d4e5f6", "Camille Martin", "camille@example.com"), "Camille", false, null, false, null, {}, {}, {}, {})
            "settings-cellars" -> CellarsSettingsPage(debugCellars, null, {}, {}, {}, {})
            "settings-cellar" -> CellarSettingsPage(debugCellars[1], "Garage", {}, {}, {}, {}, {})
            "settings-files" -> ImportExportPage(false, "Export terminé.", null, {}, {}, {})
            "settings-changelog" -> ChangelogListPage(debugChangelog, true, {}, {}, {})
            "settings-changelog-detail" -> ChangelogDetailPage(debugChangelog[0]) {}
            "settings-feedback" -> FeedbackPage(FeedbackKind.BUG, "", false, {}, {}, {}, {})
            "settings-feedback-sent" -> FeedbackPage(FeedbackKind.BUG, "", true, {}, {}, {}, {})
            "drawnBottles", "templateBottles", "familyBottles" -> DebugBottles(name)
            "wallTrial" -> SubscriptionWallPage(WallKind.TRIAL, PremiumOffer.preview, 0.42, onAction = {})
            "wallLapsed" -> SubscriptionWallPage(WallKind.LAPSED, PremiumOffer.preview, 0.42, keepsCellar = true, onAction = {})
            "wallUnavailable" -> SubscriptionWallPage(WallKind.LAPSED, emptyList(), null, onAction = {})
            "premiumPage" -> PremiumPage(PremiumTrigger.DISCOVER, PremiumOffer.preview, 0.37, false, false, {}, {})
            "wines" -> DebugWines(WinesShowcaseFixtures.wine)
            "winesBeer" -> DebugWines(WinesShowcaseFixtures.beer)
            "winesSpirits" -> DebugWines(WinesShowcaseFixtures.spirit)
            "winesEverything" -> DebugWines(WinesShowcaseFixtures.everything)
            "winesStyles" -> DebugWines(WinesShowcaseFixtures.styles)
            "winesEmpty" -> DebugWines(WinesShowcase())
            "winesShelves" -> DebugWines(WinesShowcaseFixtures.wine.copy(gifts = emptyList(), ratings = emptyList(), kinds = emptyList()))
            "wineList" -> WineListPage(WineListFilters(), WineGroup.of(WinesShowcaseFixtures.list, WineListFilters()), {}, {}, {}, {})
            "spinningBottle" -> SpinningBottle()
            "app" -> ContentView()
            else -> error("No preview named $name")
        }
    }
}

@Composable
private fun DebugWines(showcase: WinesShowcase) = WinesPage(showcase, emptyMap(), false, {}, {}, {})

private val debugCellars = listOf(
    CellarSummary("1", null, isPrimary = true, rows = 12, cols = 6, capacity = 72, placedCount = 58),
    CellarSummary("2", "Garage", isPrimary = false, rows = 6, cols = 8, capacity = 48, placedCount = 31),
    CellarSummary("3", "Placard", isPrimary = false, isOpen = true, placedCount = 9),
)

private val debugChangelog = listOf(
    ChangelogVersion("1.11", Instant.parse("2026-12-20T09:00:00Z"), listOf("Plusieurs bouteilles sont reconnues sur une seule photo.", "Une caisse se range en une fois.")),
    ChangelogVersion("1.10", Instant.parse("2026-12-05T09:00:00Z"), listOf("La cave indique les places libres.")),
)
