package com.polyforms.vinarium.shared.platform

import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import com.polyforms.vinarium.shared.reportError
import java.io.ByteArrayOutputStream

/**
 * A photo picked in the gallery or shared from another app, upright and no larger than
 * `maxDimension` on its long side. Null when it cannot be read: a photo kept in the cloud and
 * opened offline, one deleted since, a format the phone does not decode.
 *
 * `ImageDecoder` turns the photo the way its EXIF says it was held, which `BitmapFactory` leaves
 * to its caller, and decodes straight to the size asked rather than in full first.
 */
fun pickedPhoto(context: Context, uri: Uri, maxDimension: Int): Bitmap? = runCatching {
    ImageDecoder.decodeBitmap(ImageDecoder.createSource(context.contentResolver, uri)) { decoder, info, _ ->
        val (width, height) = sizeWithin(maxDimension, info.size.width, info.size.height)
        decoder.setTargetSize(width, height)
        // The photo is cropped, scaled and compressed next, which a bitmap in graphics memory is not made for.
        decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
    }
}.onFailure { reportError(it) }.getOrNull()

/** The size of a photo once its long side holds within `maxDimension`: never enlarged, never empty. */
internal fun sizeWithin(maxDimension: Int, width: Int, height: Int): Pair<Int, Int> {
    val longSide = maxOf(width, height)
    if (longSide <= maxDimension) return width to height
    fun scaled(side: Int) = maxOf(1, (side.toLong() * maxDimension / longSide).toInt())
    return scaled(width) to scaled(height)
}

/** What a photo leaves as, for the server. */
fun Bitmap.jpeg(quality: Int = 80): ByteArray = ByteArrayOutputStream().also { compress(Bitmap.CompressFormat.JPEG, quality, it) }.toByteArray()
