package com.polyforms.vinarium.features.settings

import android.content.ContentResolver
import android.net.Uri
import android.provider.DocumentsContract
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts.CreateDocument
import androidx.activity.result.contract.ActivityResultContracts.OpenDocument
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import com.polyforms.vinarium.features.settings.components.pages.ImportExportPage
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.appScope
import com.polyforms.vinarium.shared.platform.ConfirmationAlert
import com.polyforms.vinarium.shared.platform.currentNavigator
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.FileNotFoundException
import java.time.LocalDate

/** A JSON file handed over by a cloud drive often says it is plain bytes. */
private val jsonTypes = arrayOf("application/json", "text/plain", "application/octet-stream")

@Composable
internal fun ImportExportScreen() {
    val navigator = currentNavigator
    val files = LocalContext.current.applicationContext.contentResolver
    val scope = rememberCoroutineScope()
    val model = remember { ImportExportViewModel() }
    var picked by remember { mutableStateOf<Uri?>(null) }
    val save = rememberLauncherForActivityResult(CreateDocument("application/json")) { uri ->
        if (uri != null) appScope.launch { model.finishExport { files.write(uri, it) } }
    }
    val open = rememberLauncherForActivityResult(OpenDocument()) { picked = it }
    ImportExportPage(
        model.isWorking,
        model.status,
        model.error,
        onExport = { scope.launch { if (model.prepareExport()) save.launch("vinarium-${LocalDate.now()}.json") } },
        onImport = { open.launch(jsonTypes) },
        onBack = navigator::pop,
    )
    picked?.let { uri ->
        ConfirmationAlert(
            L("Confirmer l'import"),
            L("L'import remplace l'ensemble de tes données par celles du fichier. Continuer ?"),
            confirm = L("Remplacer"),
            // Once started it goes to its end: the account is being replaced.
            onConfirm = { appScope.launch { model.import { files.read(uri) } } },
            onDismiss = { picked = null },
        )
    }
}

private suspend fun ContentResolver.read(uri: Uri): ByteArray = withContext(Dispatchers.IO) {
    openInputStream(uri)?.use { it.readBytes() } ?: throw FileNotFoundException()
}

/** Writes the export; a file it could not fill is taken away rather than left empty. */
private suspend fun ContentResolver.write(uri: Uri, text: String) = withContext(Dispatchers.IO) {
    try {
        openOutputStream(uri, "wt")?.use { it.write(text.encodeToByteArray()) } ?: throw FileNotFoundException()
    } catch (failure: Exception) {
        runCatching { DocumentsContract.deleteDocument(this@write, uri) }
        throw failure
    }
}
