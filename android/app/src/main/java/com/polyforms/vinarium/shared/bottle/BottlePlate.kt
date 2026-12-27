package com.polyforms.vinarium.shared.bottle

import android.graphics.Bitmap
import android.graphics.Color
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * One channel of a picture, in linear light: the matter a bottle's photograph is worked out in
 * (`BottlePlate.swift`). Every operation gives a new plate; only `replace` writes in place.
 */
class BottlePlate(val width: Int, val height: Int, val values: FloatArray = FloatArray(width * height)) {
    val count: Int get() = width * height

    inline fun map(transform: (Float) -> Float) = BottlePlate(width, height, FloatArray(count) { transform(values[it]) })

    inline fun zip(other: BottlePlate, transform: (Float, Float) -> Float) =
        BottlePlate(width, height, FloatArray(count) { transform(values[it], other.values[it]) })

    operator fun times(other: BottlePlate) = zip(other) { a, b -> a * b }
    operator fun plus(other: BottlePlate) = zip(other) { a, b -> a + b }
    operator fun minus(other: BottlePlate) = zip(other) { a, b -> a - b }
    operator fun times(factor: Float) = map { it * factor }
    operator fun plus(term: Float) = map { it + term }

    /** `1 - self`. */
    val complement: BottlePlate get() = map { 1 - it }

    /** `e` to the power of minus each value. */
    val decay: BottlePlate get() = map { exp(-it) }

    fun clipped(low: Float, high: Float) = map { min(high, max(low, it)) }

    /** What lies on this plate once `layer`, already weighted by `cover`, is laid over it. */
    fun under(layer: BottlePlate, cover: BottlePlate) =
        BottlePlate(width, height, FloatArray(count) { values[it] * (1 - cover.values[it]) + layer.values[it] })

    fun copy() = BottlePlate(width, height, values.copyOf())

    fun rowSum(y: Int): Float {
        var sum = 0f
        for (index in y * width until (y + 1) * width) sum += values[index]
        return sum
    }

    /** The same plate another size, filtered so a thumbnail does not sparkle. */
    fun scaled(newWidth: Int, newHeight: Int): BottlePlate {
        if (newWidth == width && newHeight == height) return this
        val across = Filter.of(width, newWidth)
        val middle = FloatArray(newWidth * height)
        for (y in 0 until height) for (x in 0 until newWidth) {
            var sum = 0f
            val from = across.starts[x]
            val weights = across.weights[x]
            for (index in weights.indices) sum += values[y * width + (from + index).coerceIn(0, width - 1)] * weights[index]
            middle[y * newWidth + x] = sum
        }
        val down = Filter.of(height, newHeight)
        val result = FloatArray(newWidth * newHeight)
        for (y in 0 until newHeight) {
            val from = down.starts[y]
            down.weights[y].forEachIndexed { index, weight ->
                val source = (from + index).coerceIn(0, height - 1) * newWidth
                for (x in 0 until newWidth) result[y * newWidth + x] += middle[source + x] * weight
            }
        }
        return BottlePlate(newWidth, newHeight, result)
    }

    /**
     * Each row of the result reads one height of this plate, `rows[y]`, stretched so the pixel `x`
     * reads `offsets[y] + x * steps[y]`. A height outside the plate stays empty.
     */
    fun resampled(newWidth: Int, rows: FloatArray, offsets: FloatArray, steps: FloatArray): BottlePlate {
        val result = FloatArray(newWidth * rows.size)
        val last = max(0f, (width - 1) - 0.001f)
        for (y in rows.indices) {
            if (!(rows[y] > -1 && rows[y] < height)) continue
            val place = min(max(rows[y], 0f), max(0f, (height - 1) - 0.001f))
            val top = place.toInt()
            val part = place - top
            val upper = top * width
            val lower = if (height > 1) upper + width else upper
            for (x in 0 until newWidth) {
                val at = min(last, max(0f, offsets[y] + x * steps[y]))
                val left = at.toInt()
                val right = min(width - 1, left + 1)
                val share = at - left
                val above = values[upper + left] + (values[lower + left] - values[upper + left]) * part
                val beside = values[upper + right] + (values[lower + right] - values[upper + right]) * part
                result[y * newWidth + x] = above + (beside - above) * share
            }
        }
        return BottlePlate(newWidth, rows.size, result)
    }

    /** Every row read at the same places. */
    fun gathered(places: FloatArray): BottlePlate {
        val last = max(0f, (width - 1) - 0.001f)
        val result = FloatArray(places.size * height)
        for (x in places.indices) {
            val at = min(last, max(0f, places[x]))
            val left = at.toInt()
            val right = min(width - 1, left + 1)
            val share = at - left
            for (y in 0 until height) {
                val from = values[y * width + left]
                result[y * places.size + x] = from + (values[y * width + right] - from) * share
            }
        }
        return BottlePlate(places.size, height, result)
    }

    val transposed: BottlePlate
        get() {
            val result = FloatArray(count)
            for (y in 0 until height) for (x in 0 until width) result[x * height + y] = values[y * width + x]
            return BottlePlate(height, width, result)
        }

    fun cropped(x: Int, y: Int, w: Int, h: Int): BottlePlate {
        val result = FloatArray(w * h)
        for (line in 0 until h) System.arraycopy(values, (y + line) * width + x, result, line * w, w)
        return BottlePlate(w, h, result)
    }

    /** Puts `piece` in place at `x`, `y`; what falls outside is lost. */
    fun replace(x: Int, y: Int, piece: BottlePlate) {
        val left = max(0, -x)
        val top = max(0, -y)
        val w = min(piece.width, width - x) - left
        val h = min(piece.height, height - y) - top
        if (w <= 0 || h <= 0) return
        for (line in 0 until h) {
            System.arraycopy(piece.values, (top + line) * piece.width + left, values, (y + top + line) * width + x + left, w)
        }
    }

    /** The plate moved by whole pixels, nothing where it came from. */
    fun shifted(x: Int, y: Int) = BottlePlate(width, height).also { it.replace(x, y, this) }

    /** Blurred by a Gaussian of `sigma` pixels. */
    fun blurred(sigma: Float): BottlePlate {
        if (sigma <= 0.2f) return this
        val reach = max(1, ceil(sigma * 2.6f).toInt())
        val kernel = FloatArray(2 * reach + 1) { exp(-0.5f * ((it - reach) / sigma).pow(2)) }
        val total = kernel.sum()
        for (index in kernel.indices) kernel[index] /= total
        val middle = FloatArray(count)
        for (y in 0 until height) {
            val row = y * width
            for (x in 0 until width) {
                var sum = 0f
                for (k in kernel.indices) sum += values[row + min(width - 1, max(0, x + k - reach))] * kernel[k]
                middle[row + x] = sum
            }
        }
        val result = FloatArray(count)
        for (y in 0 until height) for (k in kernel.indices) {
            val source = min(height - 1, max(0, y + k - reach)) * width
            val weight = kernel[k]
            for (x in 0 until width) result[y * width + x] += middle[source + x] * weight
        }
        return BottlePlate(width, height, result)
    }

    /** Where each place of a scaled line reads, and how much of each (Lanczos, three lobes). */
    private class Filter(val starts: IntArray, val weights: Array<FloatArray>) {
        companion object {
            fun of(from: Int, to: Int): Filter {
                val ratio = from.toFloat() / to
                val stretch = max(1f, ratio)
                val reach = 3 * stretch
                val starts = IntArray(to)
                val weights = Array(to) { place ->
                    val center = (place + 0.5f) * ratio - 0.5f
                    val first = ceil(center - reach).toInt()
                    val last = floor(center + reach).toInt()
                    starts[place] = first
                    val raw = FloatArray(last - first + 1) { lanczos((first + it - center) / stretch) }
                    val total = raw.sum()
                    FloatArray(raw.size) { raw[it] / total }
                }
                return Filter(starts, weights)
            }

            private fun lanczos(x: Float): Float {
                if (abs(x) < 1e-5f) return 1f
                if (abs(x) >= 3f) return 0f
                val turn = (PI * x).toFloat()
                return 3 * sin(turn) * sin(turn / 3) / (turn * turn)
            }
        }
    }

    companion object {
        /** The sum of several plates, each with its weight. */
        fun blend(vararg terms: Pair<BottlePlate, Float>): BottlePlate {
            val first = terms.first().first
            val result = FloatArray(first.count)
            for ((plate, weight) in terms) {
                if (weight == 0f) continue
                for (index in result.indices) result[index] += plate.values[index] * weight
            }
            return BottlePlate(first.width, first.height, result)
        }
    }
}

/** The pixels of a picture, their colours not multiplied by the alpha, before or after the plates. */
class BottlePixels(val width: Int, val height: Int, private val pixels: IntArray) {
    /** One channel, its bytes as fractions of one: red, green, blue, alpha. */
    fun channel(index: Int, x: Int = 0, y: Int = 0, w: Int = width, h: Int = height): BottlePlate {
        val shift = SHIFTS[index]
        val result = FloatArray(w * h)
        for (line in 0 until h) for (column in 0 until w) {
            result[line * w + column] = (pixels[(y + line) * width + x + column] ushr shift and 255) / 255f
        }
        return BottlePlate(w, h, result)
    }

    /** One channel in linear light. */
    fun light(index: Int): BottlePlate {
        val shift = SHIFTS[index]
        return BottlePlate(width, height, FloatArray(width * height) { LINEAR[pixels[it] ushr shift and 255] })
    }

    companion object {
        private val SHIFTS = intArrayOf(16, 8, 0, 24)
        private val LINEAR = FloatArray(256) { linear(it / 255f) }

        /**
         * The brightness a screen shows for half the square root of a light: highlights roll off
         * over 0.7 rather than burn.
         */
        private val PRINT = IntArray(4096) { index ->
            val root = index / 4095f * 2
            val light = root * root
            val held = if (light < 0.7f) light else 0.7f + 0.3f * (1 - exp(-(light - 0.7f) / 0.3f))
            val shown = if (held <= 0.0031308f) held * 12.92f else 1.055f * held.pow(1 / 2.4f) - 0.055f
            (shown * 255 + 0.5f).toInt().coerceIn(0, 255)
        }

        fun of(bitmap: Bitmap, width: Int = bitmap.width, height: Int = bitmap.height): BottlePixels {
            val sized = if (width == bitmap.width && height == bitmap.height) bitmap else Bitmap.createScaledBitmap(bitmap, width, height, true)
            val pixels = IntArray(width * height)
            sized.getPixels(pixels, 0, width, 0, 0, width, height)
            return BottlePixels(width, height, pixels)
        }

        fun linear(value: Float): Float = if (value <= 0.04045f) value / 12.92f else ((value + 0.055f) / 1.055f).pow(2.4f)

        /** Linear light of a colour written `0xRRGGBB`. */
        fun light(hex: Int) = floatArrayOf(LINEAR[hex shr 16 and 255], LINEAR[hex shr 8 and 255], LINEAR[hex and 255])

        /** The picture of three plates of light, of their `alpha`. */
        fun picture(light: List<BottlePlate>, alpha: BottlePlate): Bitmap {
            val pixels = IntArray(alpha.count) { index ->
                val solid = alpha.values[index].coerceIn(1e-4f, 1f)
                fun shown(channel: Int): Int {
                    val root = 0.5f * sqrt((light[channel].values[index] / solid).coerceIn(0f, 4f))
                    return PRINT[(root * 4095).roundToInt().coerceIn(0, 4095)]
                }
                Color.argb((alpha.values[index].coerceIn(0f, 1f) * 255).toInt(), shown(0), shown(1), shown(2))
            }
            return Bitmap.createBitmap(pixels, alpha.width, alpha.height, Bitmap.Config.ARGB_8888)
        }
    }
}
