package com.polyforms.vinarium.shared.bottle

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import com.polyforms.vinarium.shared.AppContext
import com.polyforms.vinarium.shared.SnapshotCaches
import java.io.File
import java.security.MessageDigest
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * The bottles already developed, kept on disk: a relaunch shows them at once instead of working each
 * one out again, which takes a phone several tenths of a second a bottle. The files go with the
 * account ([SnapshotCaches]), and with the build that drew them: the next one may draw them otherwise.
 */
object BottlePrints {
    private const val MAX_BYTES = 80L * 1024 * 1024
    private const val PRUNED_EVERY = 100
    private const val FRESH = ".new"

    private val root get() = File(AppContext.get().cacheDir, SnapshotCaches.BOTTLES)
    private val build by lazy {
        val context = AppContext.get()
        context.packageManager.getPackageInfo(context.packageName, 0).lastUpdateTime.toString()
    }

    /** One picture written at a time, never under the lock the main thread takes to save a choice. */
    private val press = Mutex()
    private var written = 0

    /** `order` is a data class all the way down: what it prints says everything its picture depends on. */
    internal fun name(order: Any): String =
        MessageDigest.getInstance("SHA-256").digest(order.toString().toByteArray()).joinToString("") { "%02x".format(it) }

    private fun file(order: Any) = File(File(root, build), name(order))

    /** Null when it was never developed, or the system reclaimed it. */
    suspend fun find(order: Any): Bitmap? = withContext(Dispatchers.IO) {
        val file = file(order)
        if (!file.isFile) return@withContext null
        // The last ones seen are the last ones pruned.
        BitmapFactory.decodeFile(file.path)?.also { file.setLastModified(System.currentTimeMillis()) }
    }

    /**
     * Away from the screen that asked. `account` is the scope the picture was asked under: it never
     * lands once that account has left. A failure only costs a development.
     */
    fun keep(order: Any, picture: Bitmap, account: CoroutineScope) {
        account.launch(Dispatchers.IO) {
            press.withLock {
                val file = file(order)
                val fresh = File(file.path + FRESH)
                runCatching {
                    if (written++ % PRUNED_EVERY == 0) prune()
                    file.parentFile?.mkdirs()
                    val isWhole = fresh.outputStream().use { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }
                    // The folders are cleared under this lock, after the account's scope is called off.
                    if (isWhole) synchronized(SnapshotCaches) { if (account.isActive) fresh.renameTo(file) }
                }
                fresh.delete()
            }
        }
    }

    /** The pictures of an older build and the ones half written, then the ones unseen for longest. */
    private fun prune() {
        root.listFiles().orEmpty().filter { it.name != build }.forEach(File::deleteRecursively)
        val (halves, prints) = File(root, build).listFiles().orEmpty().partition { it.name.endsWith(FRESH) }
        halves.forEach(File::delete)
        var kept = 0L
        for (file in prints.sortedByDescending { it.lastModified() }) {
            kept += file.length()
            if (kept > MAX_BYTES) file.delete()
        }
    }
}
