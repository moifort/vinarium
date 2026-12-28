package com.polyforms.vinarium.features.dashboard

import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.day
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters
import java.time.temporal.WeekFields
import java.util.Locale
import kotlin.math.max

/**
 * How long ago a bottle moved, as the home groups its recent activity (`MovementPeriod.swift`). Weeks
 * are the calendar's: on a Monday, last Thursday belongs to last week.
 */
sealed interface MovementPeriod {
    data object Today : MovementPeriod
    data object Yesterday : MovementPeriod
    data object ThisWeek : MovementPeriod
    data object LastWeek : MovementPeriod
    data class Weeks(val count: Int) : MovementPeriod
    data class Months(val count: Int) : MovementPeriod
    data class Years(val count: Int) : MovementPeriod

    val title: String
        get() = when (this) {
            Today -> L("Aujourd’hui")
            Yesterday -> L("Hier")
            ThisWeek -> L("Cette semaine")
            LastWeek -> L("La semaine dernière")
            is Weeks -> L("Il y a %lld semaines", count)
            is Months -> if (count == 1) L("Il y a un mois") else L("Il y a %lld mois", count)
            is Years -> if (count == 1) L("Il y a un an") else L("Il y a %lld ans", count)
        }

    companion object {
        fun of(day: LocalDate, today: LocalDate = LocalDate.now(), weekStart: DayOfWeek = WeekFields.of(Locale.getDefault()).firstDayOfWeek): MovementPeriod {
            val days = ChronoUnit.DAYS.between(day, today)
            // A clock ahead is not the future.
            if (days <= 1) return if (days == 1L) Yesterday else Today
            val monday = TemporalAdjusters.previousOrSame(weekStart)
            return when (val weeks = ChronoUnit.WEEKS.between(day.with(monday), today.with(monday)).toInt()) {
                0 -> ThisWeek
                1 -> LastWeek
                2, 3 -> Weeks(weeks)
                else -> {
                    val months = max(1, ChronoUnit.MONTHS.between(day, today).toInt())
                    if (months < 12) Months(months) else Years(months / 12)
                }
            }
        }

        /** The period each move opens, null for the ones that follow in the same period. */
        fun openings(events: List<HistoryEvent>, today: LocalDate = LocalDate.now(), weekStart: DayOfWeek = WeekFields.of(Locale.getDefault()).firstDayOfWeek): List<MovementPeriod?> {
            var current: MovementPeriod? = null
            return events.map { event -> of(event.date.day, today, weekStart).takeIf { it != current }?.also { current = it } }
        }
    }
}
