package com.polyforms.vinarium.features.wines

import androidx.compose.foundation.layout.size
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.Money
import com.polyforms.vinarium.shared.MovementCellar
import com.polyforms.vinarium.shared.compact
import com.polyforms.vinarium.shared.compactDay
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.spokenDay
import java.time.Instant
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlin.math.max

/** One step of a bottle's life, already worded (`WineTimeline.Step`). */
data class StoryStep(
    val id: String,
    val symbol: String,
    /** "Entrée en cave". */
    val title: String,
    /** The word under the disc on the strip, "Entrée"; the title when null. */
    val short: String? = null,
    val occurredAt: Instant? = null,
    val attachments: List<BeverageAttachment> = emptyList(),
    /** The full day, on the trailing edge of the unfolded row: "4 oct 2026". */
    val date: String? = null,
    /** The day under the disc on the strip: "4 oct". */
    val shortDate: String? = null,
    /** What the unfolded row says under its title: "Valeur 250 €". */
    val detail: String? = null,
    /** The place shown under the title for placements, moves and exits. */
    val slot: Slot? = null,
    val state: State = State.Past,
) {
    /** The date read out, its month whole. */
    val spokenDate: String? get() = occurredAt?.day?.spokenDay ?: date
    val isWindow: Boolean get() = state is State.Window

    sealed interface Slot {
        data class Single(val stop: Stop) : Slot
        data class Move(val from: Stop, val to: Stop) : Slot
    }

    /** A place the bottle stood in, and its cellar when the slot alone would leave it in doubt. */
    data class Stop(val place: BottlePlace, val cellar: MovementCellar? = null) {
        /** The cellar to draw before the slot; one without slots is already named. */
        val namedCellar: MovementCellar? get() = cellar.takeIf { place is BottlePlace.Slot }

        /** "Garage A1", or the slot alone. */
        val text: String get() = listOfNotNull(namedCellar?.name, place.text).joinToString(" ")

        /** Where a move inside one cellar ends: the cellar was just named. */
        fun arriving(from: Stop): Stop {
            val (here, left) = (namedCellar ?: return this) to (from.cellar ?: return this)
            return if (here.isSame(left)) Stop(place) else this
        }
    }

    sealed interface State {
        data object Past : State
        data object Current : State

        /** The drinking window ahead; how much of it has gone, from 0 to 1, when both its years are known. */
        data class Window(val progress: Float?) : State
    }
}

/**
 * The bottle's life, oldest first, from what is on record: how it came, each move the cellar journal
 * kept (a removal and a placement on the same day read as one move), then the present. A bottle still
 * in the cellar ends on today, one that left on how it left. The drinking window closes either story
 * when one of its years is known: how long is left in the cellar, its bare years once out of it. Empty
 * when nothing is known of it (`WineDetailView+Timeline.swift`).
 */
class WineStory(private val wine: WineDetail, private val cellars: List<CellarSummary>, private val now: Instant) {
    val steps: List<StoryStep>
        get() {
            val steps = history().ifEmpty { return emptyList() }
            return steps + listOfNotNull(if (wine.isInCellar) drinkingWindow(wine.drinkFrom, wine.drinkUntil, now) else recordedWindow())
        }

    /** The day and month within the current year, the month and year before it. */
    private fun shortDay(date: Instant) = date.day.compact(if (date.day.year == now.day.year) "dMMM" else "MMMy")

    private fun stop(move: WineDetail.Move) = StoryStep.Stop(move.place, move.cellar?.shown(move.place, cellars.map { it.id }))
    private fun single(move: WineDetail.Move) = if (move.place.text.isEmpty()) null else StoryStep.Slot.Single(stop(move))

    private fun step(id: String, symbol: String, title: String, short: String?, date: Instant?, detail: String? = null, slot: StoryStep.Slot? = null, isCurrent: Boolean = false) =
        StoryStep(
            id, symbol, title, short, date, date = date?.day?.compactDay, shortDate = date?.let(::shortDay), detail = detail, slot = slot,
            state = if (isCurrent) StoryStep.State.Current else StoryStep.State.Past,
        )

    /** What happened to the bottle, up to today or to how it left. */
    private fun history(): List<StoryStep> {
        val steps = mutableListOf<StoryStep>()
        wine.acquisition?.let { (date, giver) ->
            val price = wine.shownPrice?.let(Money::glued)
            steps += if (giver != null) step("acquired", "gift", L("Offerte par %@", giver), L("Reçue"), date, price?.let { L("Valeur %@", it) })
            else step("acquired", "bag", L("Achetée"), L("Achat"), date, price?.let { "${L("Prix d'achat")} · $it" })
        }
        // A move writes its removal and its placement at the same instant: the removal first.
        val moves = wine.moves.sortedWith(compareBy<WineDetail.Move> { it.date }.thenBy { it.isPlacement }).toMutableList()
        // A wine placed before the journal existed still has its slot.
        val cellar = wine.cellar
        if (moves.isEmpty() && cellar?.dateIn != null) {
            val recorded = cellars.firstOrNull { it.id == cellar.cellarID }?.let { MovementCellar.of(it.id, it.name) }
            moves += WineDetail.Move(true, cellar.dateIn, cellar.recorded, cellar = recorded)
        }
        // A gift or a bare removal ends the story. A dated tasting keeps the removal in the journal,
        // even when both occurred at the same instant.
        val exit = moves.lastOrNull()?.takeIf { !wine.isInCellar && !it.isPlacement && (wine.gift != null || wine.consumption?.date == null) }
        if (exit != null) moves.removeAt(moves.lastIndex)
        steps += told(moves)
        // A planned group is not a tasting. Keep an undated rating or company on its own row once the
        // bottle is out of the cellar.
        wine.consumption?.let { consumption ->
            val tasted = consumption.date
            if (tasted == null && (wine.isInCellar || (consumption.rating == null && consumption.contacts.isEmpty()))) return@let
            val ends = !wine.isInCellar && wine.gift == null && (tasted != null || exit == null)
            steps += step("tasted", "wineglass", L("Dégustée"), null, tasted, isCurrent = ends)
            if (ends) return steps
        }
        when {
            wine.isInCellar -> steps += step("today", "wine.cellar", L("Aujourd’hui"), null, now, cellar?.dateIn?.let { timeInCellar(it, now) }, isCurrent = true)
            wine.gift != null -> {
                val slot = exit?.let(::single)
                steps += step(
                    "end", "gift", wine.gift.recipientName?.let { L("Offerte à %@", it) } ?: L("Offerte"), L("Offerte"), wine.gift.date,
                    if (slot == null) null else L("Sortie de la cave"), slot, isCurrent = true,
                )
            }
            exit != null -> steps += step("end", "tray.and.arrow.up", L("Sortie de la cave"), L("Sortie"), exit.date, exit.byName, single(exit), isCurrent = true)
        }
        return steps
    }

    private fun told(moves: List<WineDetail.Move>): List<StoryStep> = buildList {
        var index = 0
        while (index < moves.size) {
            val move = moves[index]
            val next = moves.getOrNull(index + 1)
            if (!move.isPlacement && next?.isPlacement == true && move.date.day == next.date.day) {
                val slot = when {
                    move.place.text.isEmpty() -> single(next)
                    next.place.text.isEmpty() -> single(move)
                    else -> StoryStep.Slot.Move(stop(move), stop(next))
                }
                val title = (next.byName ?: move.byName)?.let { L("Déplacée par %@", it) } ?: L("Déplacée")
                add(step("move-$index", "arrow.left.arrow.right", title, L("Déplacée"), next.date, slot = slot))
                index += 2
                continue
            }
            add(
                if (move.isPlacement) step("in-$index", "tray.and.arrow.down", L("Entrée en cave"), L("Entrée"), move.date, move.byName, single(move))
                else step("out-$index", "tray.and.arrow.up", L("Sortie de la cave"), L("Sortie"), move.date, move.byName, single(move)),
            )
            index += 1
        }
    }

    /** The window of a bottle out of the cellar: its years alone, as nothing is left to count down to. */
    private fun recordedWindow(): StoryStep? = windowSpan(wine.drinkFrom, wine.drinkUntil)?.let {
        StoryStep("window", "wineglass", L("Garde"), date = it, shortDate = it, state = StoryStep.State.Window(null))
    }

    companion object {
        /** "En cave depuis 41 jours", then in months past two months and in years past two years, as a person would say it. */
        fun timeInCellar(since: Instant, now: Instant): String {
            val zone = ZoneId.systemDefault()
            val (from, to) = since.atZone(zone) to now.atZone(zone)
            val months = ChronoUnit.MONTHS.between(from, to)
            return when {
                months >= 24 -> L("En cave depuis %lld ans", months / 12)
                months >= 2 -> L("En cave depuis %lld mois", months)
                else -> L("En cave depuis %lld jours", max(ChronoUnit.DAYS.between(from, to), 0))
            }
        }

        /** The drinking window as the story's last step. Null when neither year is known. */
        fun drinkingWindow(from: Int?, until: Int?, now: Instant): StoryStep? {
            val span = windowSpan(from, until) ?: return null
            val year = now.day.year
            val left = when {
                from != null && year < from -> L("À ouvrir à partir de %@", from.toString())
                until == null -> L("Prête à déguster")
                year > until -> L("Garde dépassée")
                year == until -> L("Dernière année de garde")
                else -> L("Encore %lld ans de garde", until - year)
            }
            val progress = when {
                from == null || until == null -> null
                until > from -> ((year - from).toFloat() / (until - from)).coerceIn(0f, 1f)
                else -> if (year >= until) 1f else 0f
            }
            return StoryStep("window", "wineglass", L("Dégustation"), date = left, shortDate = span, state = StoryStep.State.Window(progress))
        }

        /** "2021 – 2034", or the one year known. Null when neither is, or when they are reversed. */
        private fun windowSpan(from: Int?, until: Int?): String? = when {
            from != null && until != null -> if (until < from) null else "$from – $until"
            until != null -> L("Jusqu’en %@", until.toString())
            from != null -> L("Dès %@", from.toString())
            else -> null
        }
    }
}

/**
 * The full story: each day of uploads follows that day's events and precedes today and the window. The
 * compact strip stays about the wine.
 */
fun List<StoryStep>.withAttachments(attachments: List<BeverageAttachment>): List<StoryStep> {
    val result = toMutableList()
    for ((day, files) in attachments.groupBy { it.createdAt.day }.toSortedMap()) {
        val row = StoryStep(
            "attachments-$day", "paperclip", if (files.size == 1) L("Pièce jointe ajoutée") else L("Pièces jointes ajoutées"),
            occurredAt = files.first().createdAt, attachments = files, date = day.compactDay,
        )
        val index = result.indexOfFirst { step -> step.isWindow || step.id == "today" || step.occurredAt?.day?.let { it > day } == true }
        result.add(if (index < 0) result.size else index, row)
    }
    return result
}
