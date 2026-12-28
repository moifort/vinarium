package com.polyforms.vinarium.features.scan.components.pages

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.scan.BeverageEnrichment
import com.polyforms.vinarium.features.scan.ScanCellar
import com.polyforms.vinarium.features.scan.ScanDestination
import com.polyforms.vinarium.features.scan.ScanFixtures
import com.polyforms.vinarium.features.scan.ScanResult
import com.polyforms.vinarium.features.scan.ScanReviewDraft
import com.polyforms.vinarium.features.scan.ScanReviewDraft.Field
import com.polyforms.vinarium.features.scan.ScanSubmission
import com.polyforms.vinarium.features.scan.components.organisms.ScanCaseCard
import com.polyforms.vinarium.features.scan.components.organisms.ScanDetailsSheet
import com.polyforms.vinarium.features.scan.components.organisms.ScanLabelSheet
import com.polyforms.vinarium.features.scan.components.organisms.ScanTastingCard
import com.polyforms.vinarium.features.scan.components.organisms.ScanTastingDate
import com.polyforms.vinarium.features.wines.PeopleTarget
import com.polyforms.vinarium.features.wines.RecommendationDraft
import com.polyforms.vinarium.features.wines.TastingPlace
import com.polyforms.vinarium.features.wines.WineDetailContent
import com.polyforms.vinarium.features.wines.components.molecules.ActionTileKind
import com.polyforms.vinarium.features.wines.components.molecules.PlaceTile
import com.polyforms.vinarium.features.wines.components.molecules.WineActionTile
import com.polyforms.vinarium.features.wines.components.molecules.WineFactGrid
import com.polyforms.vinarium.features.wines.components.molecules.WineFavoriteButton
import com.polyforms.vinarium.features.wines.components.molecules.WineHeroRating
import com.polyforms.vinarium.features.wines.components.organisms.LocationEditorSheet
import com.polyforms.vinarium.features.wines.components.organisms.PlaceSuggestion
import com.polyforms.vinarium.features.wines.components.organisms.RecommendationSheet
import com.polyforms.vinarium.features.wines.components.organisms.WineHeroScene
import com.polyforms.vinarium.features.wines.components.organisms.WinePeopleSheet
import com.polyforms.vinarium.features.wines.components.organisms.sectionTitle
import com.polyforms.vinarium.shared.Fonts
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.atoms.ActionWorking
import com.polyforms.vinarium.shared.components.atoms.ToolbarGroup
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.atoms.WorkingLabel
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.platform.ConfirmationAlert
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.SheetBar

private sealed interface ReviewSheet {
    data class Details(val fields: Set<Field>) : ReviewSheet
    data object Company : ReviewSheet
    data object Giver : ReviewSheet
    data object Recommendation : ReviewSheet
    data object Location : ReviewSheet
    data object Label : ReviewSheet
}

/** The landscape's height: the page stands under the status bar, as a sheet. */
private val HERO = 310.dp

/**
 * The bottle as the scan read it, to check before it is saved: drawn in its landscape as on its own
 * page, its rating, its company and its place under its name, its facts in a grid where each tile
 * corrects itself, then the impressions to write on the spot (`ScanReviewPage.swift`).
 */
@Composable
fun ScanReviewPage(
    result: ScanResult,
    /** Null when the drink was named in words. */
    photo: ImageBitmap?,
    /** What the web search found, which may arrive after the page opened. */
    enrichment: BeverageEnrichment?,
    isSaving: Boolean,
    /** Where the photo was taken; its name may arrive after the page opened. */
    location: TastingPlace?,
    /** The cellar the scan was opened from. */
    cellar: ScanCellar?,
    search: suspend (String) -> List<PlaceSuggestion>,
    maxBottles: Int,
    onSubmit: (ScanSubmission) -> Unit,
    onCancel: () -> Unit,
    initial: ScanReviewDraft? = null,
) {
    val colors = Vinarium.colors
    val focus = LocalFocusManager.current
    var reading by remember { mutableStateOf(ScanReviewDraft.of(result, location)) }
    var draft by remember { mutableStateOf(initial ?: reading) }
    var sheet by remember { mutableStateOf<ReviewSheet?>(null) }
    var isLeaving by remember { mutableStateOf(false) }
    var isChoosing by remember { mutableStateOf(false) }
    var isWriting by remember { mutableStateOf(false) }

    /** Completes the reading, and the page with it, without touching what was corrected. */
    fun revise(next: ScanReviewDraft) {
        draft = draft.rebase(reading, next)
        reading = next
    }
    LaunchedEffect(enrichment) { if (enrichment != null) revise(reading.enriched(enrichment)) }
    LaunchedEffect(location) { if (location != reading.location) revise(reading.copy(location = location)) }
    fun leave() {
        if (isSaving) return
        if (draft == reading) onCancel() else isLeaving = true
    }
    BackHandler(onBack = ::leave)
    val hero = remember(draft, result.labelTraits) { WineDetailContent.Hero.of(draft.look(result.labelTraits)) }

    // Read by TalkBack; on screen the bottle takes its place.
    val title = L("Vérifier la bouteille")
    Box(Modifier.fillMaxSize().background(colors.background).semantics { paneTitle = title }) {
        Column(Modifier.fillMaxSize().imePadding().verticalScroll(rememberScrollState())) {
            Box {
                WineHeroScene(hero, HERO, bottleHeight = 250.dp, bottleTop = 16.dp)
                if (photo != null) LabelButton(photo, Modifier.align(Alignment.BottomEnd)) { sheet = ReviewSheet.Label }
            }
            Column(
                Modifier.fillMaxWidth().rising(34.dp).background(colors.background, RoundedCornerShape(topStart = 33.dp, topEnd = 33.dp)).padding(horizontal = 22.dp, vertical = 24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Identity(draft, hero) { sheet = ReviewSheet.Details(setOf(Field.NAME, Field.PRODUCER, Field.VINTAGE, Field.BEVERAGE_TYPE, Field.COLOR, Field.SUBTYPE)) }
                WineHeroRating(draft.rating, draft.isFavorite, Modifier.padding(top = 12.dp)) { draft = draft.copy(rating = it) }
                if (draft.isCase) ScanCaseCard(draft.bottles, maxBottles, Modifier.padding(top = 20.dp)) { draft = draft.copy(bottles = it) }
                Row(Modifier.fillMaxWidth().padding(top = 19.dp).height(IntrinsicSize.Max), Arrangement.spacedBy(8.dp)) {
                    val tile = Modifier.weight(1f).fillMaxHeight().heightIn(min = 112.dp)
                    WineActionTile(ActionTileKind.COMPANY, tile, draft.company) { sheet = ReviewSheet.Company }
                    // The place keeps its box while it is unknown, so nothing moves when it arrives.
                    val place = draft.location
                    if (place != null) PlaceTile(place.name, place, tile) { sheet = ReviewSheet.Location } else WineActionTile(ActionTileKind.PLACE, tile) { sheet = ReviewSheet.Location }
                }
                SectionBar(L("Informations")) {
                    Text(
                        L("modifier"), Modifier.alignByBaseline().plainClickable { sheet = ReviewSheet.Details(Field.entries.toSet()) },
                        style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.Medium), color = colors.wineInk,
                    )
                }
                WineFactGrid(draft.facts, Modifier.padding(top = 11.dp)) { sheet = ReviewSheet.Details(ScanReviewDraft.fieldsOfFact(it.id)) }
                SectionBar(L("Ma dégustation")) {
                    // Today until it is changed, so it only shows once something was said.
                    if (draft.hasTasting) ScanTastingDate(draft.tastingDate, Modifier.alignByBaseline()) { draft = draft.copy(tastingDate = it) }
                }
                ScanTastingCard(draft.tastingNotes, hero.photo, Modifier.padding(top = 11.dp).onFocusChanged { isWriting = it.hasFocus }) { draft = draft.copy(tastingNotes = it) }
                // Known before the bottle is ever opened, so apart from the tasting.
                Row(Modifier.fillMaxWidth().padding(top = 20.dp).height(IntrinsicSize.Max), Arrangement.spacedBy(8.dp)) {
                    val tile = Modifier.weight(1f).fillMaxHeight()
                    WineActionTile(ActionTileKind.GIVER, tile, listOfNotNull(draft.giver)) { sheet = ReviewSheet.Giver }
                    WineActionTile(ActionTileKind.RECOMMENDATION, tile, listOfNotNull(draft.recommender), isFilled = draft.recommendationComment.isNotEmpty()) { sheet = ReviewSheet.Recommendation }
                }
                // What the page leaves free under its content: the button, its fade and its margin.
                Spacer(Modifier.height(if (draft.bottles == null) 125.dp else 97.dp).navigationBarsPadding())
            }
        }
        // Stays where it is when the keyboard rises over it.
        Dock(draft, isSaving, Modifier.align(Alignment.BottomCenter)) {
            if (cellar?.isMeantForIt == true) onSubmit(draft.submission(ScanDestination.CELLAR, result.labelTraits)) else isChoosing = true
        }
        SheetBar(leading = { ToolbarIconButton(L("Fermer"), "xmark", onClick = ::leave) }) {
            if (isWriting) ToolbarIconButton(L("Terminé"), "checkmark") { focus.clearFocus() }
            else ToolbarGroup { WineFavoriteButton(draft.isFavorite) { draft = draft.copy(isFavorite = !draft.isFavorite) } }
        }
    }

    if (isLeaving) ConfirmationAlert(
        L("Quitter la vérification ?"), if (draft.isCase) L("La caisse ne sera pas ajoutée.") else L("La bouteille ne sera pas ajoutée."), L("Quitter"), onCancel,
    ) { isLeaving = false }
    if (isChoosing) DestinationDialog(draft.bottles ?: 1, cellar?.cellar, { isChoosing = false }) { onSubmit(draft.submission(it, result.labelTraits)) }
    val close = { sheet = null }
    Sheet(sheet, close, ground = if (sheet is ReviewSheet.Location || sheet is ReviewSheet.Label) colors.background else colors.groupedBackground) { shown ->
        when (shown) {
            is ReviewSheet.Details -> ScanDetailsSheet(shown.fields, draft, reading, close) {
                draft = it
                close()
            }
            ReviewSheet.Company -> WinePeopleSheet(PeopleTarget.COMPANY, draft.company, close) { draft = draft.copy(company = it); close(); true }
            ReviewSheet.Giver -> WinePeopleSheet(PeopleTarget.GIVER, listOfNotNull(draft.giver), close) { draft = draft.copy(giver = it.firstOrNull()); close(); true }
            ReviewSheet.Recommendation -> RecommendationSheet(RecommendationDraft(draft.recommender?.name.orEmpty(), draft.recommendationComment), draft.recommender, close) { person, said ->
                draft = draft.copy(recommender = person, recommendationComment = said.orEmpty())
                close()
                true
            }
            ReviewSheet.Location -> LocationEditorSheet(search, close) { draft = draft.copy(location = it); close() }
            ReviewSheet.Label -> if (photo != null) ScanLabelSheet(photo, close)
        }
    }
}

/** Raised over what stands above it, the room it left closed behind it. */
internal fun Modifier.rising(by: Dp) = layout { measurable, constraints ->
    val placeable = measurable.measure(constraints)
    layout(placeable.width, placeable.height - by.roundToPx()) { placeable.place(0, -by.roundToPx()) }
}

/** The photo read, small, which opens it whole. */
@Composable
private fun LabelButton(photo: ImageBitmap, modifier: Modifier, onClick: () -> Unit) = Row(
    modifier.padding(end = 18.dp, bottom = 48.dp).heightIn(min = 44.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.45f)).border(0.5.dp, Color.White.copy(alpha = 0.35f), CircleShape)
        .clickable(role = Role.Button, onClick = onClick).padding(start = 6.dp, end = 12.dp),
    Arrangement.spacedBy(6.dp), Alignment.CenterVertically,
) {
    Image(photo, null, Modifier.size(32.dp).clip(CircleShape), contentScale = ContentScale.Crop)
    Text(L("Étiquette"), style = Vinarium.type.footnote.copy(fontWeight = FontWeight.SemiBold), color = Color.White)
}

@Composable
private fun Identity(draft: ScanReviewDraft, hero: WineDetailContent.Hero, onEdit: () -> Unit) {
    val hint = L("Modifier")
    Column(Modifier.fillMaxWidth().plainClickable(onClickLabel = hint, onClick = onEdit), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) {
        Text(
            draft.name, style = TextStyle(fontSize = 34.sp, lineHeight = 41.sp, fontWeight = FontWeight.Medium, fontFamily = Fonts.serif, letterSpacing = (-1.4).sp),
            color = Vinarium.colors.label, textAlign = TextAlign.Center,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(10.dp).background(hero.swatch, CircleShape))
            Text(draft.origin, style = Vinarium.type.subheadline, color = Vinarium.colors.secondaryLabel, textAlign = TextAlign.Center)
        }
    }
}

@Composable
private fun SectionBar(title: String, trailing: @Composable RowScope.() -> Unit) = Row(Modifier.fillMaxWidth().padding(top = 24.dp), Arrangement.SpaceBetween) {
    Text(title, Modifier.alignByBaseline().semantics { heading() }, style = sectionTitle, color = Vinarium.colors.label)
    trailing()
}

/** What the button does once the bottle is checked, over a fade the page slides under. */
@Composable
private fun Dock(draft: ScanReviewDraft, isSaving: Boolean, modifier: Modifier, onAdd: () -> Unit) {
    val colors = Vinarium.colors
    val bottles = draft.bottles
    Column(
        modifier.fillMaxWidth()
            // Opaque from the warning down, which would otherwise lie over the facts.
            .background(Brush.verticalGradient(0f to colors.background.copy(alpha = 0f), (if (bottles == null) 0.22f else 0.5f) to colors.background)).navigationBarsPadding()
            .padding(horizontal = 23.dp).padding(top = 34.dp, bottom = 6.dp),
        Arrangement.spacedBy(9.dp), Alignment.CenterHorizontally,
    ) {
        if (bottles == null) Text(L("Indiquez le nombre de bouteilles de la caisse"), style = Vinarium.type.subheadline, color = colors.scanWarning, textAlign = TextAlign.Center)
        val title = when {
            bottles == null -> L("Ajouter les bouteilles")
            bottles > 1 -> L("Ajouter %lld bouteilles", bottles)
            else -> L("Ajouter la bouteille")
        }
        ActionWorking(isSaving) {
            Box(
                Modifier.fillMaxWidth().heightIn(min = 57.dp).background(colors.wineButton.copy(alpha = if (bottles == null) 0.5f else 1f), CircleShape).semantics { contentDescription = title }.plainClickable(bottles != null && !isSaving, onClick = onAdd),
                Alignment.Center,
            ) {
                CompositionLocalProvider(LocalContentColor provides Color.White.copy(alpha = if (bottles == null) 0.5f else 1f)) {
                    WorkingLabel {
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                            Icon(Symbol("plus"), null, Modifier.size(22.dp))
                            Text(title, style = Vinarium.type.headline.copy(letterSpacing = (-0.35).sp))
                        }
                    }
                }
            }
        }
    }
}

/** Put it away now, or keep it for later. */
@Composable
private fun DestinationDialog(bottles: Int, cellar: CellarSummary?, onDismiss: () -> Unit, onChoose: (ScanDestination) -> Unit) = AlertDialog(
    onDismiss,
    confirmButton = {
        Column(horizontalAlignment = Alignment.End) {
            for (choice in ScanDestination.entries) TextButton({
                onDismiss()
                onChoose(choice)
            }) { Text(choice.label(cellar)) }
            TextButton(onDismiss) { Text(L("Annuler"), color = Vinarium.colors.secondaryLabel) }
        }
    },
    title = { Text(if (bottles > 1) L("Ajouter ces %lld bouteilles", bottles) else L("Ajouter cette bouteille"), style = Vinarium.type.title3) },
    text = { Text(L("Que veux-tu en faire ?"), style = Vinarium.type.subheadline) },
)

@Preview
@Composable
private fun ScanReviewPagePreview() = PreviewSurface { ScanReviewPage(ScanFixtures.wine, null, null, false, null, null, { emptyList() }, 60, {}, {}, ScanFixtures.tasted) }
