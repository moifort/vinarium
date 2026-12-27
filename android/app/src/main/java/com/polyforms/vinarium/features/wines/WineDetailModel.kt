package com.polyforms.vinarium.features.wines

import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.shared.ActionRunner
import com.polyforms.vinarium.shared.ApiError
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.reportError
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** One bottle's page: what it holds, its calls, and what each sheet saves (`WineDetailView.swift`). */
class WineDetailModel(val wineID: String, private val preview: WinePreview?, private val client: WineClient = WineClient.live, private val photoCache: CompanionPhotoCache = CompanionPhotoCache()) {
    private val cached = WineDetailCache.entry(wineID)
    var detail by mutableStateOf(cached?.detail)
        private set
    var cellars by mutableStateOf(cached?.cellars ?: WineDetailCache.latestCellars)
        private set
    var isLoading by mutableStateOf(cached == null)
        private set
    private var isRefreshing by mutableStateOf(false)

    // The heart and the stars answer at once and save behind the page.
    private var pendingFavorite by mutableStateOf<Boolean?>(null)
    private var pendingRating by mutableStateOf<Int?>(null)
    var photos by mutableStateOf<Map<String, Thumbnail>>(emptyMap())
        private set
    var peoplePhotos by mutableStateOf(WineContactPhotos())
        private set
    private var isUploading by mutableStateOf(false)
    private var addedAttachmentID by mutableStateOf<String?>(null)
    private var revision = 0

    /** What a sheet's save failed with, and what the page's own actions did. */
    val sheet = ActionRunner()
    val action = ActionRunner()
    val attachment = ActionRunner()

    val isSavingInPlace: Boolean get() = pendingFavorite != null || pendingRating != null
    val showsScrim: Boolean get() = isRefreshing || (action.isRunning && !isSavingInPlace)
    val isFavorite: Boolean get() = pendingFavorite ?: (detail?.consumption?.isFavorite == true)
    private val isBusy get() = isSavingInPlace || action.isRunning || isRefreshing

    private val mapped by derivedStateOf {
        val wine = detail
        if (wine != null) WineDetailContent.of(wine, cellars, photos, peoplePhotos, isUploading, addedAttachmentID)
        else preview?.let { WineDetailContent.opening(it, cellars, isLoading) }
    }

    /** Null while nothing at all is known of the wine. */
    val content: WineDetailContent?
        get() {
            val content = mapped ?: return null
            if (!isSavingInPlace) return content
            return content.copy(hero = content.hero.copy(isFavorite = pendingFavorite ?: content.hero.isFavorite, rating = pendingRating ?: content.hero.rating))
        }

    suspend fun open() = coroutineScope {
        // The portraits kept on this phone never hold the network request.
        launch {
            val (company, people) = withContext(Dispatchers.IO) { photoCache.read(wineID) to photoCache.readPeople(wineID) }
            photos = company
            peoplePhotos = people
        }
        load(isForced = false)
    }

    /** A pull shows the scrim; a check behind a page already whole stays silent. */
    suspend fun load(isForced: Boolean) {
        if (isForced && detail != null) isRefreshing = true
        val asked = revision
        try {
            val loaded = WineDetailCache.fetch(wineID, isForced, client)
            // A read started before an edit must not undo it.
            if (asked == revision) {
                cellars = loaded.cellars
                detail = loaded.detail
            }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (failure: Exception) {
            // What is on screen stays.
            reportError(failure)
        } finally {
            isLoading = false
            isRefreshing = false
        }
    }

    private fun apply(saved: WineDetail) {
        revision += 1
        detail = saved
        WineDetailCache.update(saved)
    }

    suspend fun rate(stars: Int) {
        val wine = detail ?: return
        if ((wine.consumption?.rating ?: 0) == stars || isBusy) return
        pendingRating = stars
        // Zero stars erases the score.
        action.run { apply(client.save(wine.id, tasting = TastingEntry(rating = stars))) }
        pendingRating = null
    }

    /** Sends only the heart, so a favourite never changes the tasting or its date. */
    suspend fun toggleFavorite() {
        val wine = detail ?: return
        if (isBusy) return
        val favorite = wine.consumption?.isFavorite != true
        pendingFavorite = favorite
        action.run { apply(client.save(wine.id, tasting = TastingEntry(isFavorite = favorite))) }
        pendingFavorite = null
    }

    /** The viewer's one comment on the bottle, whoever owns it: a text replaces it, null erases it. */
    suspend fun comment(text: String?): Boolean {
        val wine = detail ?: return false
        return !isBusy && action.run { apply(client.comment(wine.id, text)) }
    }

    /** One save for the whole sheet, and only what was touched: a corrected name must not grow an empty tasting note. */
    suspend fun save(submission: WineEditSubmission): Boolean {
        val wine = detail ?: return false
        val (initial, sent) = WineEditFields.of(wine, photos) to submission.fields
        return sheet.run {
            val tasting = sent.tasting
            apply(
                client.save(
                    wine.id, submission.change,
                    if (tasting == initial.tasting) null else TastingEntry(tasting.consumedDate, tasting.rating, tasting.contacts.names, tasting.tastingNotes),
                    sent.gift.takeIf { it != initial.gift },
                    if (sent.recommendation == initial.recommendation) null else RecommendationEntry(sent.recommendation.recommenderName, sent.recommendation.comment),
                ),
            )
            keep(tasting.contacts)
            keep(submission.peoplePhotos)
        }
    }

    suspend fun setPeople(target: PeopleTarget, contacts: List<TastingCompanion>): Boolean {
        val wine = detail ?: return false
        return sheet.run {
            when (target) {
                PeopleTarget.GIVER -> {
                    val giver = contacts.firstOrNull()
                    if (giver?.name != wine.acquisition?.giver) {
                        apply(client.save(wine.id, WineChange(giftedBy = giver?.name, cleared = if (giver == null) setOf(WineChange.Field.GIFTED_BY) else emptySet())))
                    }
                    keep(peoplePhotos.copy(giver = giver))
                }
                PeopleTarget.COMPANY -> {
                    // A portrait changed alone never needs a request.
                    if (contacts.names != wine.consumption?.contacts.orEmpty()) apply(client.save(wine.id, tasting = TastingEntry(contacts = contacts.names)))
                    keep(contacts)
                }
            }
        }
    }

    suspend fun recommend(person: TastingCompanion?, comment: String?): Boolean {
        val wine = detail ?: return false
        return sheet.run {
            apply(client.save(wine.id, recommendation = RecommendationEntry(person?.name, comment)))
            keep(peoplePhotos.copy(recommender = person))
        }
    }

    suspend fun correctPrice(eur: Double) {
        val wine = detail ?: return
        sheet.run { apply(client.save(wine.id, WineChange(purchasePrice = eur))) }
    }

    /** "Aucun lieu" says so out loud: an absent place reads as unchanged. */
    suspend fun setPlace(place: TastingPlace?): Boolean {
        val wine = detail ?: return false
        return sheet.run { apply(client.save(wine.id, WineChange(place = place, cleared = if (place == null) setOf(WineChange.Field.PLACE) else emptySet()))) }
    }

    suspend fun consume(tasting: TastingDraft): Boolean = sheet.run {
        client.consume(wineID, TastingEntry(tasting.consumedDate, tasting.rating.takeIf { it > 0 }, tasting.contacts.names, tasting.tastingNotes.ifEmpty { null }))
        keep(tasting.contacts)
        WineDetailCache.remove(wineID)
    }

    suspend fun give(gift: GiftDraft): Boolean = sheet.run {
        client.give(wineID, gift)
        WineDetailCache.remove(wineID)
    }

    suspend fun delete(): Boolean = action.run {
        client.delete(wineID)
        withContext(Dispatchers.IO) {
            photoCache.save(emptyMap(), wineID)
            photoCache.savePeople(WineContactPhotos(), wineID)
        }
        WineDetailCache.remove(wineID)
    }

    suspend fun upload(read: suspend () -> Upload?) {
        if (isUploading) return
        isUploading = true
        attachment.run {
            val file = read() ?: throw ApiError.GraphQL(listOf(L("Fichier illisible")))
            val added = AttachmentClient.upload(wineID, file.bytes, file.name, file.contentType)
            detail?.let { apply(it.copy(attachments = it.attachments + added)) }
            addedAttachmentID = added.id
        }
        isUploading = false
    }

    suspend fun remove(file: BeverageAttachment) {
        action.run {
            AttachmentClient.delete(file.id)
            detail?.let { wine -> apply(wine.copy(attachments = wine.attachments.filter { it.id != file.id })) }
        }
    }

    /** A file read on the phone, ready to leave. */
    class Upload(val bytes: ByteArray, val name: String, val contentType: String)

    private suspend fun keep(contacts: List<TastingCompanion>) {
        if (contacts.thumbnails == photos) return
        photos = contacts.thumbnails
        withContext(Dispatchers.IO) { photoCache.save(photos, wineID) }
    }

    private suspend fun keep(people: WineContactPhotos) {
        val matching = people.matching(detail?.acquisition?.giver, detail?.recommendation?.recommenderName)
        if (matching == peoplePhotos) return
        peoplePhotos = matching
        withContext(Dispatchers.IO) { photoCache.savePeople(matching, wineID) }
    }
}
