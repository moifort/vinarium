package com.polyforms.vinarium.features.scan

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Matrix
import android.graphics.Rect
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.CaptureResult
import android.hardware.camera2.TotalCaptureResult
import android.net.Uri
import android.provider.Settings
import android.util.Size
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.OptIn
import androidx.camera.camera2.interop.Camera2Interop
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.UseCaseGroup
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.core.takePicture
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.lifecycle.awaitInstance
import androidx.camera.view.PreviewView
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect as ComposeRect
import androidx.compose.ui.geometry.Size as ViewSize
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.components.molecules.EmptyState
import com.polyforms.vinarium.shared.components.styles.VinariumTheme
import com.polyforms.vinarium.shared.platform.jpeg
import com.polyforms.vinarium.shared.reportError
import java.util.concurrent.Executors
import kotlin.math.log2
import kotlin.math.roundToInt
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

/** One label reads fine at 2400 px once the scene around it is gone; a dozen bottles take every pixel, still well under the server's 10 MB. */
private const val LABEL_SIDE = 2400
private const val SCENE_SIDE = 4032

private fun Context.allowsCamera() = ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

/** Whether the camera was refused once and Android will still ask. */
private fun Activity.canShowCameraQuestion() = ActivityCompat.shouldShowRequestPermissionRationale(this, Manifest.permission.CAMERA)

/**
 * The live camera, asked for first. It meters and advises on the part of the image where the label
 * stands, and hands back the photo cut to the viewfinder (`CameraView.swift`). Android stops showing
 * its question after two refusals: asking again then opens the app's settings.
 */
@Composable
fun CameraView(
    state: CameraState,
    /** The bottle stands in the viewfinder: the photo is cut around it. Otherwise the whole view matters and leaves as it is. */
    hasViewfinder: Boolean = true,
    /** Receives the photo, sized for the reading. */
    onCapture: (ByteArray) -> Unit,
) {
    val context = LocalContext.current
    val activity = LocalActivity.current
    var granted by remember { mutableStateOf(context.allowsCamera()) }
    var refused by remember { mutableStateOf(false) }
    // Asked again from the page, and whether Android could still show its question then.
    var couldAskAgain by remember { mutableStateOf<Boolean?>(null) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        granted = it
        refused = !it
        if (!it && couldAskAgain == false && activity?.canShowCameraQuestion() == false) {
            activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null)))
        }
        couldAskAgain = null
    }
    // Back from the settings, where the camera may have been allowed.
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { if (!granted) granted = context.allowsCamera() }
    LaunchedEffect(Unit) { if (!granted) ask.launch(Manifest.permission.CAMERA) }
    SideEffect { state.isRefused = refused && !granted }
    if (granted) return LiveCamera(state, hasViewfinder, onCapture)
    if (refused) VinariumTheme(dark = true) {
        EmptyState("camera.fill", L("Caméra indisponible"), L("Autoriser l'accès à la caméra dans les réglages permet de scanner une étiquette."), L("Autoriser"), {
            couldAskAgain = activity?.canShowCameraQuestion()
            ask.launch(Manifest.permission.CAMERA)
        })
    }
}

/** What the sensor says of itself, written by the camera's thread and read by the meter's. */
private class SensorState {
    /** In exposure value at ISO 100. */
    @Volatile var light: Double? = null
    @Volatile var isFocusing = false
    val callback = object : CameraCaptureSession.CaptureCallback() {
        override fun onCaptureCompleted(session: CameraCaptureSession, request: CaptureRequest, result: TotalCaptureResult) {
            val focus = result.get(CaptureResult.CONTROL_AF_STATE)
            isFocusing = focus == CaptureResult.CONTROL_AF_STATE_PASSIVE_SCAN || focus == CaptureResult.CONTROL_AF_STATE_ACTIVE_SCAN
            val aperture = result.get(CaptureResult.LENS_APERTURE)?.toDouble()?.takeIf { it > 0 }
            val seconds = result.get(CaptureResult.SENSOR_EXPOSURE_TIME)?.let { it / 1e9 }?.takeIf { it > 0 }
            val iso = result.get(CaptureResult.SENSOR_SENSITIVITY)?.let { it * (result.get(CaptureResult.CONTROL_POST_RAW_SENSITIVITY_BOOST) ?: 100) / 100.0 }?.takeIf { it > 0 }
            light = if (aperture == null || seconds == null || iso == null) null else log2(aperture * aperture / seconds * 100 / iso)
        }
    }
}

/** The use cases of one camera, for as long as its view stands. */
private class CameraSession(context: Context, private val state: CameraState, private val hasViewfinder: Boolean) {
    private val sensor = SensorState()
    private val frames = Executors.newSingleThreadExecutor()
    private var isClosed = false
    private var provider: ProcessCameraProvider? = null
    var camera by mutableStateOf<Camera?>(null)
        private set

    // Drawn as a texture: a surface of its own would not follow the page as it slides.
    val view = PreviewView(context).apply {
        scaleType = PreviewView.ScaleType.FILL_CENTER
        implementationMode = PreviewView.ImplementationMode.COMPATIBLE
    }
    private val capture = ImageCapture.Builder().setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY).setResolutionSelector(upTo(Size(4032, 3024))).build()

    private fun upTo(size: Size) = ResolutionSelector.Builder().setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
        .setResolutionStrategy(ResolutionStrategy(size, ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER)).build()

    /** Once the view has a size: the use cases then share what it shows. */
    suspend fun open(owner: LifecycleOwner) {
        try {
            val provider = ProcessCameraProvider.awaitInstance(view.context)
            // The view is laid out on the frame after its size is known.
            do withFrameNanos {} while (view.viewPort == null)
            if (isClosed) return
            this.provider = provider
            provider.unbindAll()
            bind(provider, owner)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            // A phone whose camera is held or missing: the page stays black, with its way out.
            reportError(failure)
        }
    }

    @OptIn(ExperimentalCamera2Interop::class)
    private fun bind(provider: ProcessCameraProvider, owner: LifecycleOwner) {
        val preview = Preview.Builder().also { Camera2Interop.Extender(it).setSessionCaptureCallback(sensor.callback) }.build()
        preview.surfaceProvider = view.surfaceProvider
        val analysis = ImageAnalysis.Builder().setResolutionSelector(upTo(Size(1440, 1080))).setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST).build()
        analysis.setAnalyzer(frames, reader(ViewSize(view.width.toFloat(), view.height.toFloat())))
        view.display?.let { capture.targetRotation = it.rotation }
        val group = UseCaseGroup.Builder().addUseCase(preview).addUseCase(capture).addUseCase(analysis).setViewPort(checkNotNull(view.viewPort)).build()
        camera = provider.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, group).also { camera ->
            state.hasTorch = camera.cameraInfo.hasFlashUnit()
            // Exposed on the label rather than on the wall behind it; the focus goes on following by itself.
            val zone = Viewfinder.labelZone(ViewSize(view.width.toFloat(), view.height.toFloat()), hasViewfinder)
            val point = view.meteringPointFactory.createPoint(zone.center.x, zone.center.y)
            camera.cameraControl.startFocusAndMetering(FocusMeteringAction.Builder(point, FocusMeteringAction.FLAG_AE).disableAutoCancel().build())
        }
    }

    /** Looks at a few frames a second and says what they show. */
    private fun reader(size: ViewSize): ImageAnalysis.Analyzer {
        val meter = FrameMeter()
        val guide = CameraGuide()
        val zone = Viewfinder.labelZone(size, hasViewfinder)
        var last = 0L
        return ImageAnalysis.Analyzer { image ->
            image.use {
                if (it.imageInfo.timestamp - last < 150_000_000) return@use
                last = it.imageInfo.timestamp
                val luma = it.planes[0]
                val area = Viewfinder.onSensor(zone, size, it.imageInfo.rotationDegrees).within(it.cropRect)
                val reading = meter.measure(luma.buffer, it.width, it.height, luma.rowStride, area, sensor.light, sensor.isFocusing) ?: return@use
                state.guidance = guide.read(reading.guidance)
            }
        }
    }

    /** Shoots once the image is sharp and still, within half a second: past that the photo is taken as it is, the shutter never refuses. */
    suspend fun shoot(): ByteArray? {
        if (camera == null || state.isShooting) return null
        state.isShooting = true
        return try {
            for (wait in 0 until 10) if (sensor.isFocusing || state.guidance == CameraGuidance.MOVING) delay(50)
            val size = ViewSize(view.width.toFloat(), view.height.toFloat())
            val image = capture.takePicture()
            withContext(Dispatchers.Default) { image.use { framed(it, size) } }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            reportError(failure)
            null
        } finally {
            state.isShooting = false
        }
    }

    /** Cut around the viewfinder, turned upright and brought down to size, in one pass. */
    private fun framed(image: ImageProxy, view: ViewSize): ByteArray {
        val degrees = image.imageInfo.rotationDegrees
        val whole = image.toBitmap()
        val kept = if (hasViewfinder) Viewfinder.onSensor(Viewfinder.photoFrame(view), view, degrees).within(image.cropRect) else IntRect(0, 0, whole.width, whole.height)
        val scale = minOf(1f, (if (hasViewfinder) LABEL_SIDE else SCENE_SIDE).toFloat() / maxOf(kept.width, kept.height))
        val turn = Matrix().apply {
            postScale(scale, scale)
            postRotate(degrees.toFloat())
        }
        return Bitmap.createBitmap(whole, kept.left, kept.top, kept.width, kept.height, turn, true).jpeg()
    }

    fun close() {
        isClosed = true
        provider?.unbindAll()
        frames.shutdown()
    }
}

/** Fractions of what the view shows, as pixels of the camera's image: the crop rectangle is that part of it. */
internal fun ComposeRect.within(crop: Rect): IntRect {
    val (x0, x1) = (crop.left + left * crop.width()).roundToInt() to (crop.left + right * crop.width()).roundToInt()
    val (y0, y1) = (crop.top + top * crop.height()).roundToInt() to (crop.top + bottom * crop.height()).roundToInt()
    return IntRect(x0.coerceIn(crop.left, crop.right - 1), y0.coerceIn(crop.top, crop.bottom - 1), x1.coerceIn(crop.left + 1, crop.right), y1.coerceIn(crop.top + 1, crop.bottom))
}

@Composable
private fun LiveCamera(state: CameraState, hasViewfinder: Boolean, onCapture: (ByteArray) -> Unit) {
    val context = LocalContext.current
    val owner = LocalLifecycleOwner.current
    val latest by rememberUpdatedState(onCapture)
    val session = remember {
        state.reset()
        CameraSession(context, state, hasViewfinder)
    }
    // Shots asked before this camera opened are not its own.
    val before = remember { state.shots }
    // Bound again when the window changes size or turns: what is metered and kept follows what is shown.
    var size by remember { mutableStateOf(IntSize.Zero) }
    LaunchedEffect(owner, size) { if (size != IntSize.Zero) session.open(owner) }
    DisposableEffect(Unit) {
        onDispose {
            session.close()
            state.reset()
        }
    }
    // Leaving the app puts the torch out: the button follows.
    LifecycleEventEffect(Lifecycle.Event.ON_STOP) { state.isTorchOn = false }
    // Never lit on its own: glass sends the light straight back.
    LaunchedEffect(session.camera, state.isTorchOn) { session.camera?.takeIf { state.hasTorch }?.cameraControl?.enableTorch(state.isTorchOn) }
    LaunchedEffect(state.shots) { if (state.shots != before) session.shoot()?.let { latest(it) } }
    AndroidView({ session.view }, Modifier.fillMaxSize().onSizeChanged { size = it })
}
