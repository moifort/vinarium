package com.polyforms.vinarium.features.settings

import android.content.ContentResolver
import android.net.Uri
import android.provider.DocumentsContract
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts.CreateDocument
import androidx.activity.result.contract.ActivityResultContracts.OpenDocument
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import com.polyforms.vinarium.features.settings.components.pages.ImportExportPage
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.accountScope
import com.polyforms.vinarium.shared.platform.ConfirmationAlert
import com.polyforms.vinarium.shared.platform.LocalOnScreen
import com.polyforms.vinarium.shared.platform.PageExit
import com.polyforms.vinarium.shared.platform.currentNavigator
import java.io.ByteArrayOutputStream
import java.io.FileNotFoundException
import java.io.OutputStream
import java.time.LocalDate
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** A JSON file handed over by a cloud drive often says it is plain bytes. */
private val jsonTypes = arrayOf("application/json", "text/plain", "application/octet-stream")

@Composable
internal fun ImportExportScreen(allowsImport: Boolean = true, exit: PageExit = PageExit.BACK, onExit: (() -> Unit)? = null) {
    val navigator = currentNavigator
    val files = LocalContext.current.applicationContext.contentResolver
    val scope = rememberCoroutineScope()
    val model = remember { ImportExportViewModel() }
    var picked by remember { mutableStateOf<Uri?>(null) }
    val save = rememberLauncherForActivityResult(CreateDocument("application/json")) { uri ->
        if (uri != null) accountScope.launch { model.finishExport { files.write(uri, it) } } else model.cancelExport()
    }
    val open = rememberLauncherForActivityResult(OpenDocument()) { picked = it }
    // Left while it works, it would say nothing of how it ended, and could be started twice.
    BackHandler(enabled = model.isWorking && LocalOnScreen.current) {}
    ImportExportPage(
        model.isWorking,
        model.status,
        model.error,
        onExport = { scope.launch { if (model.prepareExport()) save.launch("vinarium-${LocalDate.now()}.json") } },
        onImport = { open.launch(jsonTypes) },
        onBack = { if (!model.isWorking) (onExit ?: navigator::pop)() },
        allowsImport = allowsImport,
        exit = exit,
    )
    picked?.let { uri ->
        ConfirmationAlert(
            L("Confirmer l'import"),
            L("L'import remplace l'ensemble de tes données par celles du fichier. Continuer ?"),
            confirm = L("Remplacer"),
            // Once started it goes to its end: the account is being replaced.
            onConfirm = { accountScope.launch { model.import { files.read(uri) } } },
            onDismiss = { picked = null },
        )
    }
}

/** Far above any export: a photo or a film picked by mistake must not fill the memory. */
private const val MAX_IMPORT_BYTES = 32 * 1024 * 1024

/** The file, or null when it is too large to be an export. */
private suspend fun ContentResolver.read(uri: Uri): ByteArray? = withContext(Dispatchers.IO) {
    val input = openInputStream(uri) ?: throw FileNotFoundException()
    input.use {
        val kept = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        while (true) {
            val count = it.read(buffer)
            if (count < 0) return@withContext kept.toByteArray()
            if (kept.size() + count > MAX_IMPORT_BYTES) return@withContext null
            kept.write(buffer, 0, count)
        }
        @Suppress("UNREACHABLE_CODE") null
    }
}

/** Emptied first; some providers refuse the mode that says so, and empty a new file anyway. */
private fun ContentResolver.openToWrite(uri: Uri): OutputStream? = try {
    openOutputStream(uri, "wt")
} catch (_: Exception) {
    openOutputStream(uri, "w")
}

/** Writes the export; a file it could not fill is taken away rather than left empty. */
private suspend fun ContentResolver.write(uri: Uri, text: String) = withContext(Dispatchers.IO) {
    try {
        openToWrite(uri)?.use { it.write(text.encodeToByteArray()) } ?: throw FileNotFoundException()
    } catch (failure: Exception) {
        runCatching { DocumentsContract.deleteDocument(this@write, uri) }
        throw failure
    }
}
