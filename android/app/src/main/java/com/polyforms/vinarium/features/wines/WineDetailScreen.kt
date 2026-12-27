package com.polyforms.vinarium.features.wines

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.location.Geocoder
import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.result.contract.ActivityResultContracts.OpenDocument
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import androidx.core.net.toUri
import com.polyforms.vinarium.features.wines.components.molecules.WineFavoriteButton
import com.polyforms.vinarium.features.wines.components.organisms.AttachmentSource
import com.polyforms.vinarium.features.wines.components.organisms.AttachmentSourceSheet
import com.polyforms.vinarium.features.wines.components.organisms.ConsumptionSheet
import com.polyforms.vinarium.features.wines.components.organisms.GiftSheet
import com.polyforms.vinarium.features.wines.components.organisms.LocationEditorSheet
import com.polyforms.vinarium.features.wines.components.organisms.LocationMapSheet
import com.polyforms.vinarium.features.wines.components.organisms.PlaceSuggestion
import com.polyforms.vinarium.features.wines.components.organisms.PriceTrendSheet
import com.polyforms.vinarium.features.wines.components.organisms.RecommendationSheet
import com.polyforms.vinarium.features.wines.components.organisms.WineEditForm
import com.polyforms.vinarium.features.wines.components.organisms.WinePeopleSheet
import com.polyforms.vinarium.features.wines.components.pages.WineDetailPage
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.components.atoms.ToolbarGroup
import com.polyforms.vinarium.shared.components.atoms.ToolbarGroupButton
import com.polyforms.vinarium.shared.components.atoms.ToolbarIconButton
import com.polyforms.vinarium.shared.components.molecules.NotPortedYet
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.platform.ConfirmationAlert
import com.polyforms.vinarium.shared.platform.LoadingState
import com.polyforms.vinarium.shared.platform.MenuEntries
import com.polyforms.vinarium.shared.platform.MenuEntry
import com.polyforms.vinarium.shared.platform.MessageAlert
import com.polyforms.vinarium.shared.platform.PullToRefreshSurface
import com.polyforms.vinarium.shared.platform.ScreenBar
import com.polyforms.vinarium.shared.platform.Sheet
import com.polyforms.vinarium.shared.platform.blocksTouches
import com.polyforms.vinarium.shared.platform.currentNavigator
import com.polyforms.vinarium.shared.platform.pickedPhoto
import com.polyforms.vinarium.shared.platform.rememberPhotoCapture
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.time.Instant
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private sealed interface WineSheet {
    data object Edit : WineSheet
    data object Consumption : WineSheet
    data object Gift : WineSheet
    data object Recommendation : WineSheet
    data object Price : WineSheet
    data object Location : WineSheet
    data object LocationMap : WineSheet
    data object Attachment : WineSheet
    data class People(val target: PeopleTarget) : WineSheet
}

/** The bottle's page, its sheets and its menu. What the tapped row knew is drawn at once. */
@Composable
fun WineDetailScreen(wineID: String, preview: WinePreview? = null) {
    val navigator = currentNavigator
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val model = remember { WineDetailModel(wineID, preview) }
    var sheet by remember { mutableStateOf<WineSheet?>(null) }
    var isLeavingCellar by remember { mutableStateOf(false) }
    var isDeleting by remember { mutableStateOf(false) }
    var isAdjusting by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { model.open() }
    val files = rememberAttachmentPickers { read -> accountScope.launch { model.upload(read) } }

    fun onAction(action: WineAction) {
        if (model.isSavingInPlace || model.showsScrim) return
        val isMine = model.detail?.isMine == true
        when (action) {
            WineAction.RemoveFromCellar -> isLeavingCellar = true
            is WineAction.Rate -> accountScope.launch { model.rate(action.stars) }
            WineAction.Move -> navigator.push(hidesTabBar = true) { NotPortedScreen(L("Déplacer")) }
            WineAction.ShowPrice -> sheet = WineSheet.Price
            WineAction.Edit -> sheet = WineSheet.Edit
            WineAction.ShowLocation -> sheet = WineSheet.LocationMap
            WineAction.EditLocation -> if (isMine) sheet = WineSheet.Location
            WineAction.EditRecommendation -> if (isMine) sheet = WineSheet.Recommendation
            is WineAction.AddPeople -> sheet = WineSheet.People(action.target)
            WineAction.AddAttachment -> sheet = WineSheet.Attachment
            is WineAction.OpenAttachment -> scope.launch { model.action.run { context.open(AttachmentClient.download(action.attachment), action.attachment.contentType) } }
            is WineAction.DeleteAttachment -> accountScope.launch { model.remove(action.attachment) }
        }
    }

    Box(Modifier.fillMaxSize()) {
        val content = model.content
        when {
            content != null -> WineDetailPage(content, navigator::pop, ::onAction, { model.load(isForced = true) }, model::comment) {
                model.detail?.let { Bar(it, model, { sheet = it }, { isDeleting = true }) { navigator.push(hidesTabBar = true) { NotPortedScreen(L("Ajouter à la cave")) } } }
            }
            // Nothing is known: a wait, then a page that a pull asks again.
            else -> {
                if (model.isLoading) LoadingState() else PullToRefreshSurface({ model.load(isForced = true) }) { Spacer(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) }
                ScreenBar("", leading = { ToolbarIconButton(L("Retour"), "chevron.left", onClick = navigator::pop) })
            }
        }
        if (model.showsScrim) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.1f)).blocksTouches(true), contentAlignment = Alignment.Center) {
            CircularProgressIndicator(Modifier.size(24.dp), color = Vinarium.colors.secondaryLabel, strokeWidth = 2.5.dp)
        }
    }

    if (isLeavingCellar) LeaveCellarDialog({ isLeavingCellar = false }) { sheet = it }
    if (isDeleting) ConfirmationAlert(
        L("Supprimer ce vin ?"), L("Cette action est irréversible. Le vin sera supprimé de votre collection, de la cave et de toutes les données associées."), L("Supprimer"),
        onConfirm = { accountScope.launch { if (model.delete()) navigator.pop() } }, onDismiss = { isDeleting = false },
    )
    for (runner in listOf(model.action, model.attachment)) runner.message?.let { MessageAlert(L("Erreur"), it) { runner.message = null } }

    val close = { sheet = null }
    Sheet(sheet, close, ground = if (sheet is WineSheet.Location || sheet is WineSheet.LocationMap || sheet is WineSheet.Attachment) Vinarium.colors.background else Vinarium.colors.groupedBackground) { shown ->
        val wine = model.detail ?: return@Sheet
        when (shown) {
            WineSheet.Edit -> WineEditForm(remember { WineEditFields.of(wine, model.photos) }, model.peoplePhotos, context::places, close) { closing(model.save(it)) { sheet = null } }
            WineSheet.Consumption -> ConsumptionSheet(model.content?.company.orEmpty(), close) { closing(model.consume(it)) { sheet = null; navigator.pop() } }
            WineSheet.Gift -> GiftSheet(close) { closing(model.give(it)) { sheet = null; navigator.pop() } }
            WineSheet.Recommendation -> RecommendationSheet(
                RecommendationDraft(wine.recommendation?.recommenderName.orEmpty(), wine.recommendation?.comment.orEmpty()), model.content?.recommendation?.person, close,
            ) { person, comment -> closing(model.recommend(person, comment)) { sheet = null } }
            WineSheet.Price -> wine.priceTrend?.let { PriceTrendSheet(it, wine.isMine, close, model::correctPrice) }
            WineSheet.Location -> LocationEditorSheet(context::places, close) { closing(model.setPlace(it)) { sheet = null } }
            WineSheet.LocationMap -> wine.place?.let { place -> LocationMapSheet(place, wine.isMine, close, { context.openMap(place) }) { isAdjusting = true } }
            WineSheet.Attachment -> AttachmentSourceSheet(remember { context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY) }, close) {
                sheet = null
                files(it)
            }
            is WineSheet.People -> WinePeopleSheet(shown.target, model.content?.people(shown.target).orEmpty(), close) { closing(model.setPeople(shown.target, it)) { sheet = null } }
        }
    }
    // The editor opens over the map, which then shows the new place.
    Sheet(isAdjusting, { isAdjusting = false }, ground = Vinarium.colors.background) {
        LocationEditorSheet(context::places, { isAdjusting = false }) { place ->
            closing(model.setPlace(place)) {
                isAdjusting = false
                if (place == null) sheet = null
            }
        }
    }
    model.sheet.message?.let { MessageAlert(L("Erreur"), it) { model.sheet.message = null } }
}

/** Closes what asked for the save once it went through. */
private inline fun closing(isSaved: Boolean, close: () -> Unit): Boolean {
    if (isSaved) close()
    return isSaved
}

@Composable
private fun RowScope.Bar(wine: WineDetail, model: WineDetailModel, onSheet: (WineSheet) -> Unit, onDelete: () -> Unit, onPlace: () -> Unit) {
    if (wine.isMine && !wine.isInCellar && wine.recommendation != null) ToolbarIconButton(L("Ajouter à la cave"), "plus", enabled = !model.isSavingInPlace, onClick = onPlace)
    var isOpen by remember { mutableStateOf(false) }
    ToolbarGroup {
        WineFavoriteButton(model.isFavorite) { accountScope.launch { model.toggleFavorite() } }
        Box {
            ToolbarGroupButton(L("Plus"), "ellipsis") { if (!model.isSavingInPlace) isOpen = true }
            val entries = buildList {
                if (wine.isMine) {
                    add(MenuEntry.Item(L("Modifier"), "pencil") { onSheet(WineSheet.Edit) })
                    add(MenuEntry.Item(L("Conseillé par un ami"), "person.badge.plus") { onSheet(WineSheet.Recommendation) })
                }
                if (wine.isInCellar) add(MenuEntry.Item(L("Offrir"), "gift") { onSheet(WineSheet.Gift) })
                if (wine.isMine) {
                    add(MenuEntry.Divider)
                    add(MenuEntry.Item(L("Supprimer"), "trash", destructive = true, action = onDelete))
                }
            }
            MenuEntries(entries, isOpen) { isOpen = false }
        }
    }
}

@Composable
private fun LeaveCellarDialog(onDismiss: () -> Unit, onSheet: (WineSheet) -> Unit) {
    fun choose(sheet: WineSheet) {
        onDismiss()
        onSheet(sheet)
    }
    AlertDialog(
        onDismiss,
        confirmButton = {
            Row {
                TextButton({ choose(WineSheet.Gift) }) { Text(L("Offrir")) }
                TextButton({ choose(WineSheet.Consumption) }) { Text(L("Consommer")) }
            }
        },
        dismissButton = { TextButton(onDismiss) { Text(L("Annuler")) } },
        title = { Text(L("Sortir de la cave"), style = Vinarium.type.title3) },
        text = { Text(L("Comment souhaitez-vous sortir ce vin ?"), style = Vinarium.type.subheadline) },
    )
}

/** Opens the phone's camera, its photos or its files; hands back how to read what was chosen. */
@Composable
private fun rememberAttachmentPickers(onFile: (suspend () -> WineDetailModel.Upload?) -> Unit): (AttachmentSource) -> Unit {
    val context = LocalContext.current
    fun photo(uri: Uri): suspend () -> WineDetailModel.Upload? = {
        withContext(Dispatchers.IO) {
            // Recompressed before it leaves: a full capture is megabytes of detail nobody looks at on a wine page.
            pickedPhoto(context, uri, 2048)?.let { bitmap ->
                val bytes = ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.JPEG, 80, it) }.toByteArray()
                WineDetailModel.Upload(bytes, "photo-${Instant.now().epochSecond}.jpg", "image/jpeg")
            }
        }
    }
    val camera = rememberPhotoCapture { onFile(photo(it)) }
    val library = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri -> if (uri != null) onFile(photo(uri)) }
    val documents = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) onFile { withContext(Dispatchers.IO) { context.readFile(uri) } }
    }
    return { source ->
        when (source) {
            AttachmentSource.CAMERA -> camera()
            AttachmentSource.LIBRARY -> library.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
            AttachmentSource.FILES -> documents.launch(arrayOf("application/pdf", "image/*"))
        }
    }
}

private fun Context.readFile(uri: Uri): WineDetailModel.Upload? = runCatching {
    val name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
    contentResolver.openInputStream(uri)?.use { WineDetailModel.Upload(it.readBytes(), name ?: "document", contentResolver.getType(uri) ?: "application/octet-stream") }
}.getOrNull()

/** Shows a file in whatever app reads it. */
private fun Context.open(file: File, contentType: String) {
    val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
    try {
        startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, contentType).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
    } catch (missing: ActivityNotFoundException) {
        throw ApiError.GraphQL(listOf(L("Aucune app installée ne lit ce fichier.")))
    }
}

/** The place in the phone's own map app, or in the browser when it has none. */
private fun Context.openMap(place: TastingPlace) {
    val at = "${place.latitude},${place.longitude}"
    val label = Uri.encode(place.name?.ifEmpty { null } ?: at)
    try {
        startActivity(Intent(Intent.ACTION_VIEW, "geo:$at?q=$at($label)".toUri()))
    } catch (missing: ActivityNotFoundException) {
        runCatching { startActivity(Intent(Intent.ACTION_VIEW, "https://www.openstreetmap.org/?mlat=${place.latitude}&mlon=${place.longitude}#map=14/${place.latitude}/${place.longitude}".toUri())) }
    }
}

/** The places the phone's geocoder finds under these words. */
@Suppress("DEPRECATION")
internal suspend fun Context.places(query: String): List<PlaceSuggestion> = withContext(Dispatchers.IO) {
    if (!Geocoder.isPresent()) return@withContext emptyList()
    val found = try {
        Geocoder(this@places, Locale.getDefault()).getFromLocationName(query, 8).orEmpty()
    } catch (offline: IOException) {
        emptyList()
    }
    found.mapNotNull { address ->
        val line = address.getAddressLine(0)?.ifEmpty { null } ?: return@mapNotNull null
        // An establishment is told by its own name, an address by its first words.
        val name = address.featureName?.takeIf { it.any(Char::isLetter) && !line.startsWith(it) }
        val title = name ?: line.substringBefore(",").trim()
        val subtitle = if (name != null) line else line.substringAfter(",", "").trim()
        PlaceSuggestion(title, subtitle, TastingPlace(address.latitude, address.longitude, listOf(title, subtitle).filter(String::isNotEmpty).joinToString(", ")))
    }.distinctBy { it.title to it.subtitle }
}

@Composable
internal fun NotPortedScreen(title: String) {
    val navigator = currentNavigator
    Column {
        ScreenBar("", leading = { ToolbarIconButton(L("Retour"), "chevron.left", onClick = navigator::pop) })
        NotPortedYet(title)
    }
}
