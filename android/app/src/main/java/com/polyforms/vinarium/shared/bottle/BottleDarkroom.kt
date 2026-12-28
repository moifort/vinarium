package com.polyforms.vinarium.shared.bottle

import android.graphics.Bitmap
import android.util.LruCache
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlin.math.max
import kotlin.math.round

/** A bottle asked for by a screen: the wine, its words and the size it shows at. */
data class BottleOrder(val style: BottleStyle, val text: LabelText, val legible: Boolean, val height: Float, val displayScale: Float) {
    /** Pixels in a unit of the drawing. */
    val density: Float get() = height / 300 * displayScale

    companion object {
        /**
         * Close sizes share one picture, so the home (240 dp) and a wine's page (292 dp) never
         * develop the same bottle twice during the push.
         */
        fun of(style: BottleStyle, text: LabelText, legible: Boolean, height: Float, displayScale: Float) = BottleOrder(
            style, text, legible, listOf(120f, 210f, 300f).firstOrNull { height <= it } ?: round(height), max(1f, round(displayScale)),
        )
    }
}

/**
 * Where bottles are developed, one at a time and away from the main thread: a cave asks for dozens
 * at once, and each one keeps a core of the phone busy.
 */
object BottleDarkroom {
    private val pictures = object : LruCache<BottleOrder, Bitmap>(96 * 1024 * 1024) {
        override fun sizeOf(key: BottleOrder, value: Bitmap) = value.byteCount
    }
    private val turn = Mutex()

    /** The bottle, when it is already developed. */
    fun picture(order: BottleOrder): Bitmap? = pictures.get(order)

    /** The labels belong to the account that leaves. */
    fun clear() = pictures.evictAll()

    /**
     * Waits for the bottle's turn: a view gone meanwhile gives its turn away. `keep` is off for a
     * picture that is only drawn into another one.
     */
    suspend fun develop(order: BottleOrder, keep: Boolean = true): Bitmap? = picture(order) ?: turn.withLock {
        // Another view of the same wine may have been served first.
        picture(order) ?: withContext(Dispatchers.Default) { shot(order) }?.also { if (keep) pictures.put(order, it) }
    }

    /** Without waiting, for a preview that draws a single frame. */
    fun developNow(order: BottleOrder): Bitmap? = picture(order) ?: shot(order)?.also { pictures.put(order, it) }

    private fun shot(order: BottleOrder) = BottleShot.of(order.style, order.text, order.legible, order.density).develop()
}
