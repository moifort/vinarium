package com.polyforms.vinarium.shared

import java.io.File
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.serializer

/**
 * What a screen showed last time, kept on disk so a relaunch opens on it instead of on a loader: the
 * snapshot draws first, the server's answer replaces it a moment later (`SnapshotCache.swift`). The
 * screen decides what goes in: only what it opens on, never a sorted or filtered state, and never
 * more than a first page.
 */
class SnapshotCache<T>(
    /** The file's name, one per screen. */
    name: String,
    /** Bump whenever the value changes shape: an older file is then ignored. */
    private val version: Int,
    serializer: KSerializer<T>,
) {
    private val stored = Stored.serializer(serializer)
    private val file by lazy { File(SnapshotCaches.folder, "$name.json") }

    /** Null when there is no usable file: a first launch, a cache the system reclaimed, an older shape. */
    fun read(): T? = runCatching {
        SnapshotCaches.json.decodeFromString(stored, file.readText()).takeIf { it.version == version }?.value
    }.getOrNull()

    /** A failure is swallowed: a snapshot that cannot be written costs a loader at the next launch. */
    fun write(value: T) {
        runCatching {
            SnapshotCaches.folder.mkdirs()
            val fresh = File(SnapshotCaches.folder, "${file.name}.new")
            fresh.writeText(SnapshotCaches.json.encodeToString(stored, Stored(version, value)))
            fresh.renameTo(file)
        }
    }

    fun remove() {
        file.delete()
    }
}

/** Forgets every screen's snapshot when the session ends: the next account never reads this one's cellar. */
object SnapshotCaches {
    internal val json = Json { ignoreUnknownKeys = true }
    val folder: File get() = File(AppContext.get().cacheDir, "snapshots")

    /** What else each feature keeps in memory for the account; run by [clear]. */
    private val kept = mutableListOf<() -> Unit>()

    fun alsoClear(forget: () -> Unit) {
        kept += forget
    }

    fun clear() {
        folder.deleteRecursively()
        kept.forEach { it() }
    }
}

@Serializable
private data class Stored<T>(val version: Int, val value: T)
