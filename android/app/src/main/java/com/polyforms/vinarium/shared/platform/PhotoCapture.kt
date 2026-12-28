package com.polyforms.vinarium.shared.platform

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import java.io.File
import kotlinx.coroutines.launch

/**
 * Takes one photo with the phone's own camera app; hands back where it was written. The app declares
 * the camera for its scans, so the phone asks for that permission here too.
 */
@Composable
fun rememberPhotoCapture(onPhoto: (Uri) -> Unit): () -> Unit {
    val context = LocalContext.current
    var target by rememberSaveable { mutableStateOf<Uri?>(null) }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { isTaken -> target?.takeIf { isTaken }?.let(onPhoto) }
    fun shoot() {
        val file = File(File(context.cacheDir, "captures").apply { mkdirs() }, "capture.jpg")
        target = FileProvider.getUriForFile(context, "${context.packageName}.files", file).also(camera::launch)
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { isGranted -> if (isGranted) shoot() }
    return {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) shoot()
        else permission.launch(Manifest.permission.CAMERA)
    }
}
