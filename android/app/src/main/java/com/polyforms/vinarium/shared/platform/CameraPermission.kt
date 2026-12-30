package com.polyforms.vinarium.shared.platform

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect

private fun Context.allowsCamera() = ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

/** Whether the camera was refused once and Android will still ask. */
private fun Activity.canExplainCamera() = ActivityCompat.shouldShowRequestPermissionRationale(this, Manifest.permission.CAMERA)

private fun Activity.openAppSettings() = startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))

class CameraPermission internal constructor(
    val isGranted: Boolean,
    /** Refused since this screen opened, and not allowed since. */
    val isRefused: Boolean,
    /** Asks, or opens the app's settings once Android no longer shows its question. */
    val request: () -> Unit,
)

/** The camera's permission, read again when the screen comes back from the settings. */
@Composable
fun rememberCameraPermission(onGranted: () -> Unit = {}): CameraPermission {
    val context = LocalContext.current
    val activity = LocalActivity.current
    val granted by rememberUpdatedState(onGranted)
    var isGranted by remember { mutableStateOf(context.allowsCamera()) }
    var refusals by remember { mutableStateOf(emptyList<PermissionRefusal>()) }
    var wasExplainable by remember { mutableStateOf(false) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        isGranted = it
        if (it) {
            refusals = emptyList()
            granted()
        } else {
            val refusal = PermissionRefusal(wasExplainable, activity?.canExplainCamera() == true)
            refusals = (refusals + refusal).takeLast(2)
            // Asked twice and nothing was drawn: the press that asked still leads somewhere.
            if (refusal.isUnclear && permissionStep(refusals) == PermissionStep.OPEN_SETTINGS) activity?.openAppSettings()
        }
    }
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) {
        if (!isGranted && context.allowsCamera()) {
            isGranted = true
            refusals = emptyList()
        }
    }
    return CameraPermission(isGranted, isRefused = refusals.isNotEmpty() && !isGranted) {
        when (permissionStep(refusals)) {
            PermissionStep.ASK -> {
                wasExplainable = activity?.canExplainCamera() == true
                ask.launch(Manifest.permission.CAMERA)
            }
            PermissionStep.OPEN_SETTINGS -> activity?.openAppSettings()
        }
    }
}
