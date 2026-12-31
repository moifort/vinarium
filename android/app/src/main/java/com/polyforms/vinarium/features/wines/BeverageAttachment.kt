package com.polyforms.vinarium.features.wines

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import android.util.LruCache
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.core.graphics.createBitmap
import com.polyforms.vinarium.graphql.DeleteAttachmentMutation
import com.polyforms.vinarium.graphql.PrepareAttachmentUploadMutation
import com.polyforms.vinarium.graphql.RegisterAttachmentMutation
import com.polyforms.vinarium.graphql.fragment.BeverageAttachmentFields
import com.polyforms.vinarium.shared.AppContext
import com.polyforms.vinarium.shared.GraphQLClient
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Moment
import com.polyforms.vinarium.shared.SnapshotCaches
import com.polyforms.vinarium.shared.parseDate
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URI
import java.time.Instant
import kotlin.math.max
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable

/** A file hung on a bottle's sheet: a label photo, the cellar it came from, an invoice. */
@Serializable
data class BeverageAttachment(
    val id: String,
    /** A photo is shown in the gallery, anything else is opened as a document. */
    val isImage: Boolean,
    val fileName: String,
    val contentType: String,
    val size: Long,
    /** Signed for one hour, for this file only. */
    val url: String,
    val createdAt: Moment,
) {
    companion object {
        fun of(f: BeverageAttachmentFields) =
            BeverageAttachment(f.id, f.kind.rawValue.equals("image", ignoreCase = true), f.fileName, f.contentType, f.size.toLong(), f.url, parseDate(f.createdAt) ?: Instant.now())
    }
}

/**
 * Attaching a file takes three steps, and the bytes never go through the API: the server signs an
 * upload URL for one object, the phone sends the file straight to storage, then the server is told it
 * landed (`AttachmentAPI.swift`).
 */
object AttachmentClient {
    suspend fun upload(wineID: String, bytes: ByteArray, fileName: String, contentType: String): BeverageAttachment {
        val prepared = GraphQLClient.perform(PrepareAttachmentUploadMutation(wineID, contentType, bytes.size), changesData = false).prepareAttachmentUpload
        // The signature covers the content type: a value that differs at all is refused by the bucket.
        request(prepared.uploadUrl) {
            requestMethod = "PUT"
            doOutput = true
            setRequestProperty("Content-Type", prepared.contentType)
            setFixedLengthStreamingMode(bytes.size)
            outputStream.use { it.write(bytes) }
        }
        return BeverageAttachment.of(GraphQLClient.perform(RegisterAttachmentMutation(wineID, prepared.attachmentId, fileName)).registerAttachment.beverageAttachmentFields)
    }

    suspend fun delete(id: String) {
        GraphQLClient.perform(DeleteAttachmentMutation(id), changesData = false)
        AttachmentImages.remove(id)
    }

    suspend fun bytes(url: String): ByteArray = request(url)

    /** Pulls a file down to a local copy another app can open, under its real name. */
    suspend fun download(attachment: BeverageAttachment): File {
        val file = File(File(AppContext.get().cacheDir, "shared/${attachment.id.replace('/', '_')}"), attachment.fileName.replace('/', '_'))
        val bytes = bytes(attachment.url)
        return withContext(Dispatchers.IO) {
            file.parentFile?.mkdirs()
            file.apply { writeBytes(bytes) }
        }
    }

    /** The body of a successful answer. */
    private suspend fun request(url: String, prepare: HttpURLConnection.() -> Unit = {}): ByteArray = withContext(Dispatchers.IO) {
        val connection = URI(url).toURL().openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 20_000
            connection.readTimeout = 120_000
            connection.prepare()
            if (connection.responseCode !in 200..299) throw IOException(L("Erreur serveur (%lld)", connection.responseCode))
            connection.inputStream.use { it.readBytes() }
        } finally {
            connection.disconnect()
        }
    }
}

/** At most `limit` bytes: a file picked may be larger than the memory. */
internal fun InputStream.readUpTo(limit: Int): ByteArray {
    val out = ByteArrayOutputStream()
    val chunk = ByteArray(64 * 1024)
    while (out.size() < limit) {
        val read = read(chunk, 0, minOf(chunk.size, limit - out.size()))
        if (read < 0) break
        out.write(chunk, 0, read)
    }
    return out.toByteArray()
}

/**
 * The photos and the first pages of the documents already pulled down, by the attachment's own id
 * rather than by its short-lived address: reopening a sheet shows them at once. A document's page
 * stays in memory, never its source.
 */
object AttachmentImages {
    private val memory = object : LruCache<String, Bitmap>(40 * 1024) {
        override fun sizeOf(key: String, value: Bitmap) = value.allocationByteCount / 1024
    }
    private val folder get() = File(AppContext.get().cacheDir, "attachments")

    init {
        SnapshotCaches.alsoClear(memory::evictAll)
    }

    fun cached(id: String): Bitmap? = memory.get(id)

    suspend fun image(attachment: BeverageAttachment): Bitmap? {
        cached(attachment.id)?.let { return it }
        val file = File(folder, attachment.id.replace('/', '_'))
        return try {
            withContext(Dispatchers.IO) {
                if (!attachment.isImage) {
                    if (attachment.contentType != "application/pdf") return@withContext null
                    return@withContext firstPage(AttachmentClient.bytes(attachment.url))
                }
                (if (file.exists()) decode(file.readBytes()) else null) ?: AttachmentClient.bytes(attachment.url).let { bytes ->
                    decode(bytes)?.also {
                        folder.mkdirs()
                        file.writeBytes(bytes)
                    }
                }
            }?.also { memory.put(attachment.id, it) }
        } catch (failure: IOException) {
            // Offline: the row keeps the file's symbol.
            null
        }
    }

    fun remove(id: String) {
        memory.remove(id)
        File(folder, id.replace('/', '_')).delete()
    }

    /** No larger than a thumbnail needs: the photo is up to 2048 pixels a side. */
    private fun decode(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / (sample * 2) >= 512) sample *= 2
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    private fun firstPage(bytes: ByteArray): Bitmap? {
        val file = File.createTempFile("page", ".pdf", AppContext.get().cacheDir)
        return try {
            file.writeBytes(bytes)
            PdfRenderer(ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)).use { document ->
                document.openPage(0).use { page ->
                    val scale = 480f / page.width
                    createBitmap(480, max(1, (page.height * scale).toInt())).also {
                        it.eraseColor(android.graphics.Color.WHITE)
                        page.render(it, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    }
                }
            }
        } catch (failure: Exception) {
            // Locked or damaged: its symbol stands for it.
            null
        } finally {
            file.delete()
        }
    }
}
