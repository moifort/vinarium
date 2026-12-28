package com.polyforms.vinarium.shared.bottle

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import com.polyforms.vinarium.shared.AppContext
import com.polyforms.vinarium.shared.reportError
import java.io.IOException
import java.io.InputStream
import kotlin.math.roundToInt
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.Json

/** The files the iOS app ships too: photographs, sheets of glass, landscapes, catalogues. */
object ArtworkFiles {
    private val json = Json { ignoreUnknownKeys = true }

    /** A unit test, which has no Android, reads them from the project. */
    internal var open: (String) -> InputStream = { AppContext.get().assets.open(it) }

    fun text(name: String): String? = try {
        open(name).bufferedReader().use { it.readText() }
    } catch (error: IOException) {
        reportError(error)
        null
    }

    fun bitmap(name: String): Bitmap? = try {
        open("${name.removeSuffix(".webp")}.webp").use {
            BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inScaled = false })
        }
    } catch (error: IOException) {
        reportError(error)
        null
    }

    internal inline fun <reified T> decoded(name: String): T? = text(name)?.let { json.decodeFromString<T>(it) }
}

/**
 * The bottles the app was given to photograph: for each outline, one grey sheet holding what light
 * does in that glass, traced once by a renderer. Colours are not in the sheets: `BottlePhotograph`
 * adds them.
 */
@Serializable
class BottleGlassware(
    /** Pixels in a millimetre. */
    val density: Float,
    /** The brightest value a layer holds. */
    val scales: Map<String, Float>,
    val bottles: Map<String, Model>,
    val closures: Map<String, Closure>,
    /** Half the width of the neck the closures were photographed on. */
    val closureNeck: Float,
) {
    /** Lengths in millimetres, heights counted from the mouth. */
    @Serializable
    class Model(
        val height: Float,
        val radius: Float,
        val neck: Float,
        /** Where the neck starts to widen, where the body reaches its width. */
        val shoulder: List<Float>,
        /** Half the width of the picture. */
        val half: Float,
        /** How far down the foil was photographed. */
        val foil: Float? = null,
        val tiles: Map<String, List<Int>>,
    ) {
        /** The pixels of a layer, at a share of the size it was photographed at. */
        fun size(share: Float): Pair<Int, Int>? =
            tiles["a"]?.let { (it[2] * share).roundToInt() to (it[3] * share).roundToInt() }
    }

    @Serializable
    class Closure(
        val rect: List<Int>,
        /** How far the picture goes above the mouth and below it. */
        val over: Float,
        val bottom: Float,
        val half: Float,
    )

    fun sheet(model: String): BottlePixels? = Companion.sheet("glass-$model")

    /** One layer of a bottle at the size asked for, its values back from the square root they are kept as. */
    fun layer(name: String, model: Model, sheet: BottlePixels, width: Int, height: Int): BottlePlate {
        val rect = model.tiles[name] ?: return BottlePlate(width, height)
        val kept = sheet.channel(1, rect[0], rect[1], rect[2], rect[3]).scaled(width, height)
        if (name == "a" || name == "f") return kept.clipped(0f, 1f)
        val scale = scales[name] ?: 1f
        return kept.map { it * it * scale }
    }

    companion object {
        /** The room left above the mouth and under the foot of every picture, in millimetres. */
        const val MARGIN = 2f

        val shipped: BottleGlassware? by lazy { ArtworkFiles.decoded("glassware.json") }

        /** Decoded sheets, a few megabytes each. */
        private val sheets = object : LruCache<String, BottlePixels>(32 * 1024 * 1024) {
            override fun sizeOf(key: String, value: BottlePixels) = value.width * value.height * 4
        }

        /** A resource by its name: `glass-<outline>`, or a drink photographed whole. */
        fun sheet(name: String): BottlePixels? {
            sheets.get(name)?.let { return it }
            val bitmap = ArtworkFiles.bitmap(name) ?: return null
            return BottlePixels.of(bitmap).also { sheets.put(name, it); bitmap.recycle() }
        }
    }
}
