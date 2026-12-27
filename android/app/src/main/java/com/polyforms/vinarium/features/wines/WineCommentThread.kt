package com.polyforms.vinarium.features.wines

import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.compact
import com.polyforms.vinarium.shared.day
import java.time.YearMonth
import java.util.Locale

/**
 * The foot of a bottle's sheet, read as Messages draws a group: each housemate's comment, then their
 * verdict said in words, the viewer's own comment in its place, oldest first, the month written over
 * the first line of each month. One comment per person: not a conversation.
 */
object WineCommentThread {
    sealed interface Line {
        /** The month the lines under it were said in. */
        data class Month(val month: YearMonth) : Line

        /** A housemate's words. `showsName` on their first line, `showsAvatar` on their last, as Messages signs a run of lines. */
        data class Other(val name: String, val text: String, val showsName: Boolean, val showsAvatar: Boolean, val isVerdict: Boolean) : Line

        /** The viewer's own comment. */
        data class Mine(val text: String) : Line
    }

    /** The lines, oldest first; the opinions come sorted from the server. The viewer's own stars and heart are on the hero. */
    fun lines(opinions: List<WineOpinion>, ownerName: String?): List<Line> = buildList {
        var month: YearMonth? = null
        for (opinion in opinions) {
            val verdict = if (opinion.isMine) null else verdict(opinion)
            val said = listOfNotNull(opinion.comment?.let { it to false }, verdict?.let { it to true }).ifEmpty { continue }
            opinion.saidAt?.let { YearMonth.from(it.day) }?.takeIf { it != month }?.let {
                month = it
                add(Line.Month(it))
            }
            if (opinion.isMine) {
                add(Line.Mine(said[0].first))
                continue
            }
            val name = opinion.authorName ?: ownerName ?: L("Membre du foyer")
            said.forEachIndexed { index, (text, isVerdict) -> add(Line.Other(name, text, index == 0, index == said.lastIndex, isVerdict)) }
        }
    }

    /** A housemate's stars said in words: a heart is "J'ai adoré ❤️", stars are a short verdict followed by the score. */
    fun verdict(opinion: WineOpinion): String? {
        if (opinion.isFavorite) return L("J'ai adoré ❤️")
        val rating = opinion.rating ?: return null
        val score = rating.toString()
        return when {
            rating >= 5 -> L("J'ai adoré, %@/5", score)
            rating == 4 -> L("J'ai beaucoup aimé, %@/5", score)
            rating == 3 -> L("Pas mal, %@/5", score)
            rating == 2 -> L("Bof, %@/5", score)
            else -> L("Je n'ai pas aimé, %@/5", score)
        }
    }

    /** The month over a run of lines, as Messages heads a day: "Octobre 2026". */
    fun monthTitle(month: YearMonth): String = month.atDay(1).compact("MMMMy").replaceFirstChar { it.titlecase(Locale.getDefault()) }
}
