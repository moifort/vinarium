package com.polyforms.vinarium.features.scan

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.IntRect
import java.nio.ByteBuffer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class CameraGuidanceTest {
    private fun reading(light: Double? = 8.0, burnt: Double = 0.0, edges: Double = 0.03, change: Double = 0.0, focusing: Boolean = false) = CameraReading(light, burnt, edges, change, focusing).guidance

    @Test
    fun `one thing is said at a time, the worst first`() {
        assertEquals(CameraGuidance.READY, reading())
        assertEquals(CameraGuidance.TOO_DARK, reading(light = 2.0, change = 20.0, burnt = 0.2))
        assertEquals(CameraGuidance.MOVING, reading(change = 20.0, burnt = 0.2))
        assertEquals(CameraGuidance.GLARE, reading(burnt = 0.2))
        assertEquals(CameraGuidance.FRAMING, reading(focusing = true))
        assertEquals(CameraGuidance.FRAMING, reading(edges = 0.001))
    }

    @Test
    fun `a phone that does not tell its light is never too dark`() = assertEquals(CameraGuidance.READY, reading(light = null))

    @Test
    fun `a message shows once it held, longer when it takes the ready one away`() {
        val guide = CameraGuide()
        assertEquals(CameraGuidance.FRAMING, guide.read(CameraGuidance.READY))
        assertEquals(CameraGuidance.READY, guide.read(CameraGuidance.READY))
        assertEquals(CameraGuidance.READY, guide.read(CameraGuidance.MOVING))
        assertEquals(CameraGuidance.READY, guide.read(CameraGuidance.MOVING))
        assertEquals(CameraGuidance.MOVING, guide.read(CameraGuidance.MOVING))
    }

    private fun frame(side: Int, grey: (Int, Int) -> Int) = ByteBuffer.wrap(ByteArray(side * side) { grey(it % side, it / side).toByte() })

    @Test
    fun `the meter tells a flat wall, a printed label, a glare and a shake`() {
        val side = 200
        val all = IntRect(0, 0, side, side)
        fun FrameMeter.look(frame: ByteBuffer) = checkNotNull(measure(frame, side, side, side, all, 8.0, false))
        val wall = frame(side) { _, _ -> 120 }
        val label = frame(side) { x, _ -> if (x / 5 % 2 == 0) 230 else 20 }
        assertEquals(0.0, FrameMeter().look(wall).edges, 0.0)
        assertTrue(FrameMeter().look(label).edges > 0.012)
        assertEquals(1.0, FrameMeter().look(frame(side) { _, _ -> 255 }).burnt, 0.0)
        val meter = FrameMeter()
        meter.look(wall)
        assertEquals(0.0, meter.look(wall).change, 0.0)
        assertEquals(60.0, meter.look(frame(side) { _, _ -> 180 }).change, 0.01)
        assertNull(meter.measure(wall, side, side, side, IntRect(0, 0, 40, 40), 8.0, false))
    }

    @Test
    fun `a part of the view finds its place on a sensor lying on its side`() {
        // The top left quarter of the view.
        val part = Rect(0f, 0f, 50f, 100f)
        val view = Size(100f, 200f)
        assertEquals(Rect(0f, 0f, 0.5f, 0.5f), Viewfinder.onSensor(part, view, 0))
        // Turned clockwise to stand upright: its top left corner was the bottom left one.
        assertEquals(Rect(0f, 0.5f, 0.5f, 1f), Viewfinder.onSensor(part, view, 90))
        assertEquals(Rect(0.5f, 0.5f, 1f, 1f), Viewfinder.onSensor(part, view, 180))
        assertEquals(Rect(0.5f, 0f, 1f, 0.5f), Viewfinder.onSensor(part, view, 270))
    }

    @Test
    fun `the photo keeps the frame and a margin, within the view`() {
        for (view in listOf(Size(1080f, 2400f), Size(1080f, 1920f), Size(1600f, 2560f))) {
            val kept = Viewfinder.photoFrame(view)
            val frame = Viewfinder.frame(view)
            assertTrue(kept.left >= 0 && kept.top >= 0 && kept.right <= view.width && kept.bottom <= view.height)
            assertTrue(kept.contains(frame.topLeft) && kept.contains(frame.bottomRight - Offset(1f, 1f)))
            assertTrue(frame.contains(Viewfinder.labelZone(view, true).center))
        }
    }
}
