package com.polyforms.vinarium.shared.platform

import androidx.core.location.LocationManagerCompat

import android.os.CancellationSignal

import android.location.LocationManager

import android.location.Location

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.os.Build
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import java.io.IOException
import java.util.Locale
import kotlin.coroutines.resume
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

private val PERMISSIONS = arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)

private fun Context.allowsLocation() = PERMISSIONS.any { ContextCompat.checkSelfPermission(this, it) == PackageManager.PERMISSION_GRANTED }

/**
 * Where the phone is, once: the question is asked the first time, never again after a refusal.
 * Null when it was refused, or when the phone does not know soon enough.
 */
@Composable
fun rememberCurrentLocation(): suspend () -> Location? {
    val context = LocalContext.current
    val activity = LocalActivity.current
    val answer = remember { mutableStateOf<CompletableDeferred<Unit>?>(null) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { answer.value?.complete(Unit) }
    return remember(context, activity) {
        suspend {
            val wasRefused = activity != null && PERMISSIONS.any { ActivityCompat.shouldShowRequestPermissionRationale(activity, it) }
            if (!context.allowsLocation() && !wasRefused) {
                val asked = CompletableDeferred<Unit>()
                answer.value = asked
                ask.launch(PERMISSIONS)
                asked.await()
            }
            if (context.allowsLocation()) context.currentLocation() else null
        }
    }
}

@SuppressLint("MissingPermission")
private suspend fun Context.currentLocation(): Location? {
    val manager = getSystemService(LocationManager::class.java) ?: return null
    val fused = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) LocationManager.FUSED_PROVIDER else LocationManager.NETWORK_PROVIDER
    val provider = listOf(fused, LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER).firstOrNull { it in manager.allProviders && manager.isProviderEnabled(it) } ?: return null
    return withTimeoutOrNull(20_000) {
        suspendCancellableCoroutine { waiting ->
            val cancel = CancellationSignal()
            waiting.invokeOnCancellation { cancel.cancel() }
            try {
                LocationManagerCompat.getCurrentLocation(manager, provider, cancel, ContextCompat.getMainExecutor(this@currentLocation)) { if (waiting.isActive) waiting.resume(it) }
            } catch (refused: SecurityException) {
                // The GPS alone asks for the precise position, which may not have been granted.
                waiting.resume(null)
            }
        }
    }
}

/** "Bordeaux, France", as the phone's geocoder names a point. Null when it does not answer. */
@Suppress("DEPRECATION")
suspend fun Context.placeName(latitude: Double, longitude: Double): String? = withContext(Dispatchers.IO) {
    if (!Geocoder.isPresent()) return@withContext null
    val address = try {
        Geocoder(this@placeName, Locale.getDefault()).getFromLocation(latitude, longitude, 1)?.firstOrNull()
    } catch (offline: IOException) {
        null
    } ?: return@withContext null
    listOfNotNull(address.locality ?: address.subAdminArea ?: address.adminArea, address.countryName).joinToString(", ").ifEmpty { address.getAddressLine(0) }
}
