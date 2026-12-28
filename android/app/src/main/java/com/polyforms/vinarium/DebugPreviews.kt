package com.polyforms.vinarium

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.unit.dp
import com.polyforms.vinarium.features.auth.components.pages.LoginPage
import com.polyforms.vinarium.features.cellar.CaveSearch
import com.polyforms.vinarium.features.cellar.CaveSearchTag
import com.polyforms.vinarium.features.cellar.CellarFixtures
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.cellar.DrinkKind
import com.polyforms.vinarium.features.cellar.JournalDay
import com.polyforms.vinarium.features.cellar.JournalFilter
import com.polyforms.vinarium.features.cellar.components.pages.BottleMovePage
import com.polyforms.vinarium.features.cellar.components.pages.CaveAction
import com.polyforms.vinarium.features.cellar.components.pages.CellarLayoutPage
import com.polyforms.vinarium.features.cellar.components.pages.CellarNamePage
import com.polyforms.vinarium.features.cellar.components.pages.CellarPage
import com.polyforms.vinarium.features.cellar.components.pages.CellarPlacementPage
import com.polyforms.vinarium.features.cellar.components.pages.JournalContent
import com.polyforms.vinarium.features.cellar.components.pages.JournalPage
import com.polyforms.vinarium.features.cellar.components.pages.PlacedWine
import com.polyforms.vinarium.features.dashboard.DashboardFixtures
import com.polyforms.vinarium.features.dashboard.components.organisms.FavoriteConfirmationSheet
import com.polyforms.vinarium.features.dashboard.components.pages.DashboardPage
import com.polyforms.vinarium.features.dashboard.home
import com.polyforms.vinarium.features.onboarding.cellarPresets
import com.polyforms.vinarium.features.onboarding.components.pages.DimensionsPage
import com.polyforms.vinarium.features.onboarding.components.pages.FirstNamePage
import com.polyforms.vinarium.features.onboarding.components.pages.PresetChoicePage
import com.polyforms.vinarium.features.onboarding.components.pages.SummaryPage
import com.polyforms.vinarium.features.onboarding.components.pages.WelcomePage
import com.polyforms.vinarium.features.scan.CameraBar
import com.polyforms.vinarium.features.scan.CameraGuidance
import com.polyforms.vinarium.features.scan.CameraState
import com.polyforms.vinarium.features.scan.ScanFixtures
import com.polyforms.vinarium.features.scan.ScanResult
import com.polyforms.vinarium.features.scan.ScanReviewDraft
import com.polyforms.vinarium.features.scan.bottles.BottleScanFixtures
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleChecklistPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleCorrectionPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottlePlacementPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleScanDonePage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleScanFailurePage
import com.polyforms.vinarium.features.scan.bottles.components.pages.BottleScanWaitPage
import com.polyforms.vinarium.features.scan.bottles.components.pages.PlacementContent
import com.polyforms.vinarium.features.scan.components.organisms.AddWineSheet
import com.polyforms.vinarium.features.scan.components.organisms.ScanDetailsSheet
import com.polyforms.vinarium.features.scan.components.organisms.Shutter
import com.polyforms.vinarium.features.scan.components.organisms.ViewfinderOverlay
import com.polyforms.vinarium.features.scan.components.pages.ScanAnalyzingPage
import com.polyforms.vinarium.features.scan.components.pages.ScanConfirmationPage
import com.polyforms.vinarium.features.scan.components.pages.ScanNoResultPage
import com.polyforms.vinarium.features.scan.components.pages.ScanReviewPage
import com.polyforms.vinarium.features.search.SearchFilters
import com.polyforms.vinarium.features.search.SearchHit
import com.polyforms.vinarium.features.search.SearchResults
import com.polyforms.vinarium.features.search.components.pages.SearchPage
import com.polyforms.vinarium.features.settings.Account
import com.polyforms.vinarium.features.settings.ChangelogVersion
import com.polyforms.vinarium.features.settings.components.pages.CellarSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.CellarsSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.ChangelogDetailPage
import com.polyforms.vinarium.features.settings.components.pages.ChangelogListPage
import com.polyforms.vinarium.features.settings.components.pages.FeedbackPage
import com.polyforms.vinarium.features.settings.components.pages.ImportExportPage
import com.polyforms.vinarium.features.settings.components.pages.JoinHouseholdPage
import com.polyforms.vinarium.features.settings.components.pages.ProfileSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.SettingsHomePage
import com.polyforms.vinarium.features.settings.components.pages.SharingSettingsPage
import com.polyforms.vinarium.features.settings.components.pages.householdPreview
import com.polyforms.vinarium.features.subscription.PremiumOffer
import com.polyforms.vinarium.features.subscription.PremiumTrigger
import com.polyforms.vinarium.features.subscription.components.pages.PremiumPage
import com.polyforms.vinarium.features.subscription.components.pages.SubscriptionWallPage
import com.polyforms.vinarium.features.subscription.components.pages.WallKind
import com.polyforms.vinarium.features.wines.KnownPeople
import com.polyforms.vinarium.features.wines.LocalKnownPeople
import com.polyforms.vinarium.features.wines.PeopleTarget
import com.polyforms.vinarium.features.wines.PriceTrend
import com.polyforms.vinarium.features.wines.RecommendationDraft
import com.polyforms.vinarium.features.wines.TastingCompanion
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.features.wines.WineContactPhotos
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.WineDetailFixtures
import com.polyforms.vinarium.features.wines.WineGroup
import com.polyforms.vinarium.features.wines.WineListFilters
import com.polyforms.vinarium.features.wines.WinesShowcase
import com.polyforms.vinarium.features.wines.WinesShowcaseFixtures
import com.polyforms.vinarium.features.wines.components.molecules.WineFavoriteButton
import com.polyforms.vinarium.features.wines.components.organisms.AttachmentSourceSheet
import com.polyforms.vinarium.features.wines.components.organisms.ConsumptionSheet
import com.polyforms.vinarium.features.wines.components.organisms.GiftSheet
import com.polyforms.vinarium.features.wines.components.organisms.LocationMapSheet
import com.polyforms.vinarium.features.wines.components.organisms.PriceTrendSheet
import com.polyforms.vinarium.features.wines.components.organisms.RecommendationSheet
import com.polyforms.vinarium.features.wines.components.organisms.WineEditForm
import com.polyforms.vinarium.features.wines.components.organisms.WinePeopleSheet
import com.polyforms.vinarium.features.wines.components.organisms.WineTimeline
import com.polyforms.vinarium.features.wines.components.pages.WineDetailPage
import com.polyforms.vinarium.features.wines.components.pages.WineListPage
import com.polyforms.vinarium.features.wines.components.pages.WinesPage
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.FeedbackKind
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.components.atoms.ToolbarGroup
import com.polyforms.vinarium.shared.components.atoms.ToolbarGroupButton
import com.polyforms.vinarium.shared.components.organisms.SpinningBottle
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.shell.LaunchCurtain
import com.polyforms.vinarium.shared.shell.UpdateRequiredView
import java.time.Instant

/** The pages a debug build opens by name, drawn from fixtures: a capture never waits on a sign-in. */
@Composable
fun DebugPreviews(name: String) {
    Box(Modifier.fillMaxSize().background(if (name.startsWith("onboarding") || name.startsWith("settings") || (name.endsWith("Sheet") && name !in listOf("attachmentSheet", "locationSheet")) || name == "wineEdit") Vinarium.colors.groupedBackground else Vinarium.colors.background)) {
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
            "wineDetail" -> DebugWine(WineDetailFixtures.complete)
            "wineDetailActions" -> DebugWine(WineDetailFixtures.bare, 1400)
            "wineDetailHistory" -> WineTimeline(WineDetailFixtures.complete.timeline, Modifier.statusBarsPadding().padding(horizontal = 24.dp), attachments = WineDetailFixtures.complete.attachments, startsExpanded = true)
            "wineDetailScrolled" -> DebugWine(WineDetailFixtures.complete, 900)
            "wineDetailPrice" -> DebugWine(WineDetailFixtures.priced)
            "wineDetailUnplaced" -> DebugWine(WineDetailFixtures.unplaced)
            "wineDetailBare" -> DebugWine(WineDetailFixtures.bare)
            "wineDetailShared" -> DebugWine(WineDetailFixtures.shared)
            "wineDetailOut" -> DebugWine(WineDetailFixtures.tasted(listOf("Jean", "Marie")))
            "wineDetailSolo" -> DebugWine(WineDetailFixtures.tasted(emptyList()))
            "wineDetailCellars" -> DebugWine(WineDetailFixtures.cellars)
            "wineDetailReserve" -> DebugWine(WineDetailFixtures.reserve)
            "wineDetailForeign" -> DebugWine(WineDetailFixtures.foreign)
            "wineDetailCupboard" -> DebugWine(WineDetailFixtures.cupboard)
            "priceSheet" -> PriceTrendSheet(PriceTrend.sample(24.0, 34.0), true, {}) {}
            "consumptionSheet" -> WithPeople { ConsumptionSheet(emptyList(), {}) { true } }
            "giftSheet" -> WithPeople { GiftSheet({}) { true } }
            "recommendationSheet" -> WithPeople { RecommendationSheet(RecommendationDraft("Marie Martin", "Un classique"), null, {}) { _, _ -> true } }
            "peopleSheet" -> WithPeople { WinePeopleSheet(PeopleTarget.COMPANY, listOf(TastingCompanion("Camille Roy")), {}) { true } }
            "locationSheet" -> LocationMapSheet(TastingPlace(45.0436, -0.6731, "Margaux, France"), true, {}, {}, {})
            "attachmentSheet" -> AttachmentSourceSheet(true, {}) {}
            "wineEdit" -> WithPeople { WineEditForm(WineDetailFixtures.fields, WineContactPhotos(), { emptyList() }, {}) { true } }
            "spinningBottle" -> SpinningBottle()
            "dashboard" -> DashboardPage(DashboardFixtures.home) {}
            "dashboardSingle" -> DashboardPage(DashboardFixtures.singleCellar) {}
            "dashboardLarge" -> DashboardPage(DashboardFixtures.large) {}
            "dashboardUnconfigured" -> DashboardPage(DashboardFixtures.unconfigured) {}
            "dashboardCellars" -> DashboardPage(DashboardFixtures.mixed) {}
            "dashboardCupboard" -> DashboardPage(DashboardFixtures.cupboard) {}
            "dashboardShelves" -> DashboardPage(DashboardFixtures.home.copy(featured = emptyList(), cellars = emptyList())) {}
            "dashboardEmpty" -> DashboardPage(DashboardFixtures.empty) {}
            "favoriteSheet" -> FavoriteConfirmationSheet(DashboardFixtures.home.featured[2], false, {}) {}
            "search" -> SearchPage("margaux", SearchFilters(colors = setOf(WineColor.RED)), SearchResults(WinesShowcaseFixtures.list.map { SearchHit(it, emptyList()) }, 80), true, false, false, {}, {}, {}) {}
            "searchStart" -> SearchPage("", SearchFilters(), SearchResults(), false, false, false, {}, {}, {}) {}
            "cellar" -> DebugCave()
            "cellarOne" -> CellarPage(CellarFixtures.cave("bas"), onAction = {})
            "cellarFree" -> CellarPage(CellarFixtures.cave("garage", freeOnly = true), onAction = {})
            "cellarReserve" -> CellarPage(CellarFixtures.cave("reserve"), onAction = {})
            "cellarSearch" -> CellarPage(CellarFixtures.cave("bas", CaveSearch(listOf(CaveSearchTag.Drink(DrinkKind.RED)))), startsSearching = true, onAction = {})
            "cellarFound" -> CellarPage(CellarFixtures.cave(search = CaveSearch(text = "ch")), onAction = {})
            "cellarCases" -> CellarPage(CellarFixtures.cave("bas", cuvees = CellarFixtures.withCases), onAction = {})
            "cupboard" -> CellarPage(CellarFixtures.cave("placard"), onAction = {})
            "cellarEmpty" -> CellarPage(CellarFixtures.cave("garage", cuvees = emptyList()), onAction = {})
            "bottleMove" -> BottleMovePage(CellarFixtures.move("bas", cellars = CellarFixtures.cellars.take(1))) {}
            "bottleMoveMulti" -> BottleMovePage(CellarFixtures.move("bas")) {}
            "bottleMoveReserve" -> BottleMovePage(CellarFixtures.move("reserve", cellars = CellarFixtures.cellars.takeLast(1))) {}
            "bottleMoveOpen" -> BottleMovePage(CellarFixtures.move("placard")) {}
            "bottleFill" -> BottleMovePage(CellarFixtures.move("bas", isFilling = true)) {}
            "journal" -> JournalPage(JournalContent(L("Toutes les caves"), JournalDay.group(CellarFixtures.history().events))) {}
            "journalEmpty" -> JournalPage(JournalContent("Garage", emptyList(), JournalFilter.EXITS)) {}
            "cellarName" -> CellarNamePage("", {}, {}, {})
            "cellarLayout" -> CellarLayoutPage("Garage", false, {}, {}, {})
            "placement" -> CellarFixtures.moveGrid("bas").let { CellarPlacementPage(PlacedWine("1", "Pavillon Rouge", color = WineColor.RED, vintage = 2015), it.shownRows(freeOnly = true), it.cellars, it.cellar, "A3", false, {}, {}) {} }
            "addWineSheet" -> AddWineSheet("", true, {}, {}) {}
            "scanCamera" -> DebugCamera()
            "scanAnalyzing" -> ScanAnalyzingPage()
            "scanNoResult" -> ScanNoResultPage(false) {}
            "scanConfirmation" -> ScanConfirmationPage("La Grange des Pères", BeverageType.WINE, WineColor.RED, BottlePlace.Slot("A2")) {}
            "scanReview" -> DebugReview(ScanFixtures.wine)
            "scanReviewBeer" -> DebugReview(ScanFixtures.beer)
            "scanReviewCase" -> DebugReview(ScanFixtures.case)
            "scanReviewCaseUnknown" -> DebugReview(ScanFixtures.caseUnknown)
            "scanReviewTasted" -> DebugReview(ScanFixtures.wine, ScanFixtures.tasted)
            "scanDetails" -> ScanDetailsSheet(ScanReviewDraft.Field.entries.toSet(), ScanFixtures.tasted, ScanFixtures.tasted, {}) {}
            "bottleScan" -> BottleChecklistPage(BottleScanFixtures.shelf, setOf(0, 1, 2, 3), 60) {}
            "bottleScanMixed" -> BottleChecklistPage(BottleScanFixtures.mixed, setOf(0, 1, 2, 3, 4), 60) {}
            "bottleScanCases" -> BottleChecklistPage(BottleScanFixtures.withCases, setOf(0, 1, 2, 3), 60) {}
            "bottleScanDropped" -> BottleChecklistPage(BottleScanFixtures.shelf, setOf(1, 2), 60) {}
            "bottleScanUnreadable" -> BottleChecklistPage(BottleScanFixtures.unreadable, emptySet(), 60) {}
            "bottleScanCorrect" -> BottleCorrectionPage(BottleScanFixtures.shelf[0], true, {}, {}) {}
            "bottleScanReading" -> BottleScanWaitPage(L("Lecture des étiquettes"), emptyList()) {}
            "bottleScanAdding" -> BottleScanWaitPage(L("Ajout en cours"), BottleScanFixtures.mixed.map { it.look })
            "bottleScanNoLabel" -> BottleScanFailurePage(false, {}, {}) {}
            "bottleScanUnread" -> BottleScanFailurePage(true, {}, {}) {}
            "bottleScanPlace" -> BottlePlacementPage(BottleScanFixtures.placing()) {}
            "bottleScanPlaceLarge" -> BottlePlacementPage(BottleScanFixtures.placing(plan = BottleScanFixtures.largePlan)) {}
            "bottleScanPlaceOpen" -> BottlePlacementPage(BottleScanFixtures.placing(open = true)) {}
            "bottleScanPlaceCase" -> BottlePlacementPage(BottleScanFixtures.placing(BottleScanFixtures.caseBottle, count = 6, packing = PlacementContent.Packing.Whole(true))) {}
            "bottleScanDone" -> BottleScanDonePage(BottleScanFixtures.placed) {}
            "bottleScanDoneCases" -> BottleScanDonePage(BottleScanFixtures.placedCases) {}
            "sharing" -> SharingSettingsPage(householdPreview, false, null, false, {}, {}) {}
            "sharingNone" -> SharingSettingsPage(null, false, null, false, {}, {}) {}
            "joinHousehold" -> JoinHouseholdPage("K7M2QX", false, false, null, {}) {}
            "joinedHousehold" -> JoinHouseholdPage("K7M2QX", false, true, null, {}) {}
            "app" -> ContentView()
            else -> error("No preview named $name")
        }
    }
}

@Composable
private fun DebugReview(result: ScanResult, draft: ScanReviewDraft? = null) = WithPeople { ScanReviewPage(result, null, null, false, null, null, { emptyList() }, 60, {}, {}, draft) }

/** The strip changes the cellar, as in the app. */
@Composable
private fun DebugCave() {
    var selected by remember { mutableStateOf<String?>(null) }
    CellarPage(CellarFixtures.cave(selected)) { if (it is CaveAction.Select) selected = it.cellarID }
}

/** The controls over a grey scene: a preview has no camera. */
@Composable
private fun DebugCamera() = Box(Modifier.fillMaxSize().background(Color.Gray)) {
    ViewfinderOverlay(CameraGuidance.READY)
    CameraBar(remember { CameraState().apply { hasTorch = true } }) {}
    Shutter(isReady = true, isShooting = false, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 32.dp)) {}
}

@Composable
private fun DebugWines(showcase: WinesShowcase) = WinesPage(showcase, emptyMap(), false, {}, {}, {})

@Composable
private fun DebugWine(content: WineDetailContent, scrolled: Int = 0) = WineDetailPage(content, {}, {}, {}, { true }, startsScrolled = scrolled.dp) {
    ToolbarGroup {
        WineFavoriteButton(content.hero.isFavorite) {}
        ToolbarGroupButton("Plus", "ellipsis") {}
    }
}

@Composable
private fun WithPeople(content: @Composable () -> Unit) = CompositionLocalProvider(LocalKnownPeople provides KnownPeople.preview(), content = content)

private val debugCellars = listOf(
    CellarSummary("1", null, isPrimary = true, rows = 12, cols = 6, capacity = 72, placedCount = 58),
    CellarSummary("2", "Garage", isPrimary = false, rows = 6, cols = 8, capacity = 48, placedCount = 31),
    CellarSummary("3", "Placard", isPrimary = false, isOpen = true, placedCount = 9),
)

private val debugChangelog = listOf(
    ChangelogVersion("1.11", Instant.parse("2026-12-20T09:00:00Z"), listOf("Plusieurs bouteilles sont reconnues sur une seule photo.", "Une caisse se range en une fois.")),
    ChangelogVersion("1.10", Instant.parse("2026-12-05T09:00:00Z"), listOf("La cave indique les places libres.")),
)
