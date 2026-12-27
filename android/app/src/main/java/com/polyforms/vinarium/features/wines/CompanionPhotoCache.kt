package com.polyforms.vinarium.features.wines

import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.polyforms.vinarium.shared.AppContext
import com.polyforms.vinarium.shared.SnapshotCache
import com.polyforms.vinarium.shared.SnapshotCaches
import java.security.MessageDigest
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.builtins.MapSerializer
import kotlinx.serialization.builtins.serializer

/**
 * Each viewer has one tasting per bottle, and one list of the people they already named, whose
 * portraits follow the exact name from bottle to bottle. Never across accounts: the folder is a cache,
 * left out of backups and cleared at sign-out; the app falls back to initials when it is gone.
 */
class CompanionPhotoCache(private val userID: String? = currentUserID()) {
    /** Hashed with the account, null once that account has left. The empty id keys what belongs to the account itself. */
    private fun key(wineID: String = ""): String? {
        if (userID == null || userID != currentUserID()) return null
        return MessageDigest.getInstance("SHA-256").digest("$userID\u0000$wineID".toByteArray()).joinToString("") { "%02x".format(it) }
    }

    private fun company(wineID: String) = key(wineID)?.let { SnapshotCache("tasting-$it", 1, companySerializer) }
    private fun people(wineID: String) = key(wineID)?.let { SnapshotCache("wine-people-$it", 1, WineContactPhotos.serializer()) }
    private val knownPeople get() = key()?.let { SnapshotCache("known-people-$it", 1, ListSerializer(KnownPerson.serializer())) }

    /** Signing out empties the folder. A write it overtook takes itself back. */
    private fun <T> keep(value: T, snapshot: SnapshotCache<T>) {
        snapshot.write(value)
        if (userID != currentUserID()) snapshot.remove()
    }

    fun readPeople(wineID: String): WineContactPhotos = people(wineID)?.read() ?: WineContactPhotos()

    fun savePeople(photos: WineContactPhotos, wineID: String) {
        val snapshot = people(wineID) ?: return
        if (photos == WineContactPhotos()) snapshot.remove() else keep(photos, snapshot)
    }

    fun read(wineID: String): Map<String, Thumbnail> = company(wineID)?.read().orEmpty()

    fun save(photos: Map<String, Thumbnail>, wineID: String) {
        val snapshot = company(wineID) ?: return
        if (photos.isEmpty()) snapshot.remove() else keep(photos, snapshot)
    }

    fun readKnownPeople(): List<KnownPerson>? = knownPeople?.read()

    fun saveKnownPeople(people: List<KnownPerson>) {
        knownPeople?.let { keep(people, it) }
    }

    companion object {
        private val companySerializer = MapSerializer(String.serializer(), Thumbnail.serializer())

        private fun currentUserID(): String? =
            if (FirebaseApp.getApps(AppContext.get()).isEmpty()) null else FirebaseAuth.getInstance().currentUser?.uid

        /**
         * Every portrait kept with a bottle, by name, the latest file winning. Read once, the first time
         * the list of known people is built: the folder only holds the account that is signed in.
         */
        fun portraitsByName(): Map<String, Thumbnail> = buildMap {
            for (file in SnapshotCaches.folder.listFiles().orEmpty().sortedBy { it.lastModified() }) {
                val name = file.name.removeSuffix(".json")
                if (name.startsWith("tasting-")) {
                    SnapshotCache(name, 1, companySerializer).read()?.let(::putAll)
                } else if (name.startsWith("wine-people-")) {
                    val photos = SnapshotCache(name, 1, WineContactPhotos.serializer()).read()
                    for (person in listOfNotNull(photos?.giver, photos?.recommender)) person.thumbnail?.let { put(person.name, it) }
                }
            }
        }
    }
}
