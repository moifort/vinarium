package com.polyforms.vinarium.shared.bottle

import android.graphics.Bitmap
import android.util.LruCache
import com.polyforms.vinarium.shared.SnapshotCaches
import com.polyforms.vinarium.shared.accountScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.isActive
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

    init {
        // The labels belong to the account that leaves.
        SnapshotCaches.alsoClear(pictures::evictAll)
    }

    /** Waits for the bottle's turn, unless an earlier launch developed it: a view gone meanwhile gives its turn away. */
    suspend fun develop(order: BottleOrder): Bitmap? {
        picture(order)?.let { return it }
        val account = accountScope
        BottlePrints.find(order)?.let { print -> return print.also { if (account.isActive) pictures.put(order, it) } }
        return turn.withLock {
            // Another view of the same wine may have been served first.
            picture(order) ?: withContext(Dispatchers.Default) { shot(order) }?.also {
                if (account.isActive) pictures.put(order, it)
                BottlePrints.keep(order, it, account)
            }
        }
    }

    /**
     * The bottle drawn into another picture, the only one kept. Both are made in the same turn: the
     * next order for that picture finds it `done` rather than developing the bottle again.
     */
    suspend fun developInto(order: BottleOrder, done: () -> Bitmap?, draw: (Bitmap) -> Bitmap): Bitmap? = turn.withLock {
        done() ?: withContext(Dispatchers.Default) { (picture(order) ?: shot(order))?.let(draw) }
    }

    /** Without waiting, for a preview that draws a single frame. */
    fun developNow(order: BottleOrder): Bitmap? = picture(order) ?: shot(order)?.also { pictures.put(order, it) }

    private fun shot(order: BottleOrder) = BottleShot.of(order.style, order.text, order.legible, order.density).develop()
}
