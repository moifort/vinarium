package com.polyforms.vinarium.features.scan

import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.IntRect
import java.nio.ByteBuffer
import kotlin.math.abs

/** What the camera says about the picture it is about to take, one thing at a time. */
enum class CameraGuidance { /** Nothing sharp in the frame yet. */ FRAMING, TOO_DARK, GLARE, MOVING, READY }

/** Shared by the camera, which writes it, and the controls drawn over it. */
class CameraState {
    var guidance by mutableStateOf(CameraGuidance.FRAMING)
    var hasTorch by mutableStateOf(false)

    /** The reader said no to the camera: there is nothing to frame nor to shoot. */
    var isRefused by mutableStateOf(false)
    var isTorchOn by mutableStateOf(false)

    /** From the tap on the shutter to the photo. */
    var isShooting by mutableStateOf(false)

    /** Counts the taps on the shutter. One that lands while a photo is taken is ignored. */
    var shots by mutableIntStateOf(0)
        private set

    fun shoot() {
        if (!isShooting) shots += 1
    }

    fun reset() {
        guidance = CameraGuidance.FRAMING
        hasTorch = false
        isTorchOn = false
        isShooting = false
    }
}

/** Where the bottle stands, and what the photo keeps, in a view of the given size. */
object Viewfinder {
    /** Tall like a bottle. */
    fun frame(size: Size): Rect {
        val height = size.height * 0.625f
        val width = minOf(size.width * 0.66f, height * 0.5f)
        return Rect(Offset((size.width - width) / 2, size.height * 0.134f), Size(width, height))
    }

    /** The frame and a margin, wider on the sides so a label shot from up close is not cut. */
    fun photoFrame(size: Size): Rect {
        val frame = frame(size)
        val (x, y) = frame.width * 0.2f to frame.height * 0.08f
        return Rect(frame.left - x, frame.top - y, frame.right + x, frame.bottom + y).intersect(Rect(Offset.Zero, size))
    }

    /** Where the label is expected. */
    fun labelZone(size: Size, hasViewfinder: Boolean): Rect {
        if (!hasViewfinder) return Rect(size.width * 0.1f, size.height * 0.2f, size.width * 0.9f, size.height * 0.8f)
        val frame = frame(size)
        return Rect(Offset(frame.left + frame.width * 0.2f, frame.top + frame.height * 0.4f), Size(frame.width * 0.6f, frame.height * 0.5f))
    }

    /**
     * A part of the view as fractions of the camera's own image, which lies on its side: `degrees` is
     * how far that image turns clockwise to stand upright.
     */
    fun onSensor(part: Rect, view: Size, degrees: Int): Rect {
        val (left, right) = part.left / view.width to part.right / view.width
        val (top, bottom) = part.top / view.height to part.bottom / view.height
        return when (degrees) {
            90 -> Rect(top, 1 - right, bottom, 1 - left)
            180 -> Rect(1 - right, 1 - bottom, 1 - left, 1 - top)
            270 -> Rect(1 - bottom, left, 1 - top, right)
            else -> Rect(left, top, right, bottom)
        }
    }
}

/** One look at the part of the image where the label stands. */
data class CameraReading(
    /** Light on the scene, in exposure value at ISO 100: unlike the brightness of the image, it does not mistake a dark bottle for a dark room. Null when the phone does not say. */
    val light: Double?,
    /** Share of burnt out pixels. */
    val burnt: Double,
    /** Share of pixels standing on a crisp edge. */
    val edges: Double,
    /** Mean change since the last look, in grey levels. */
    val change: Double,
    val isFocusing: Boolean,
) {
    val guidance: CameraGuidance
        get() = when {
            light != null && light < 3 -> CameraGuidance.TOO_DARK
            change > 9 -> CameraGuidance.MOVING
            burnt > 0.06 -> CameraGuidance.GLARE
            edges > 0.012 && !isFocusing -> CameraGuidance.READY
            else -> CameraGuidance.FRAMING
        }
}

/** Keeps the message from flickering: a new one shows once it held. */
class CameraGuide {
    private var shown = CameraGuidance.FRAMING
    private var pending = CameraGuidance.FRAMING
    private var held = 0

    fun read(guidance: CameraGuidance): CameraGuidance {
        held = if (guidance == pending) held + 1 else 1
        pending = guidance
        if (held >= if (shown == CameraGuidance.READY) 3 else 2) shown = guidance
        return shown
    }
}

/** Reads the brightness plane of a frame, a few times a second, on the phone. */
class FrameMeter {
    private var grid: IntArray? = null

    /** `area` is in pixels of the frame. Null when it is too small to say anything. */
    fun measure(luma: ByteBuffer, width: Int, height: Int, bytesPerRow: Int, area: IntRect, light: Double?, isFocusing: Boolean): CameraReading? {
        val x0 = maxOf(2, area.left)
        val x1 = minOf(width - 2, area.right)
        val y0 = maxOf(2, area.top)
        val y1 = minOf(height - 2, area.bottom)
        if (x1 - x0 <= SIDE * 2 || y1 - y0 <= SIDE * 2) return null
        fun at(index: Int) = luma.get(index).toInt() and 0xFF
        var count = 0
        var burnt = 0
        var edges = 0
        val sums = IntArray(SIDE * SIDE)
        val counts = IntArray(SIDE * SIDE)
        for (y in y0 until y1 step 3) {
            val row = (y - y0) * SIDE / (y1 - y0) * SIDE
            for (x in x0 until x1 step 3) {
                val i = y * bytesPerRow + x
                val value = at(i)
                count += 1
                if (value >= 250) burnt += 1
                // Two pixels away: a video frame is softened by its own scaling.
                val around = at(i - 2) + at(i + 2) + at(i - 2 * bytesPerRow) + at(i + 2 * bytesPerRow)
                if (abs(4 * value - around) >= 72) edges += 1
                val cell = row + (x - x0) * SIDE / (x1 - x0)
                sums[cell] += value
                counts[cell] += 1
            }
        }
        val means = IntArray(sums.size) { sums[it] / maxOf(counts[it], 1) }
        val change = grid?.let { before -> means.indices.sumOf { abs(means[it] - before[it]) }.toDouble() / means.size } ?: 0.0
        grid = means
        return CameraReading(light, burnt.toDouble() / count, edges.toDouble() / count, change, isFocusing)
    }

    private companion object {
        const val SIDE = 24
    }
}
