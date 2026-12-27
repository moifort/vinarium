package com.polyforms.vinarium.features.settings

import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/** Who is signed in, as the profile shows it. */
data class Account(val uid: String, val name: String?, val email: String?) {
    val shortUid: String get() = uid.take(8) + "…"
}

data class ChangelogVersion(val version: String, val date: Instant?, val notes: List<String>) {
    fun dateText(style: FormatStyle, zone: ZoneId = ZoneId.systemDefault()): String? =
        date?.let { DateTimeFormatter.ofLocalizedDate(style).withLocale(Locale.getDefault()).withZone(zone).format(it) }
}

data class CellarSettingsInfo(val rows: Int, val cols: Int, val zones: Int, val capacity: Int, val placedCount: Int)

/** The updated grid, or a refusal carrying how many placed bottles would fall outside of it. */
sealed interface ReconfigureOutcome {
    data class Success(val info: CellarSettingsInfo) : ReconfigureOutcome
    data class Blocked(val outOfBounds: Int) : ReconfigureOutcome
}

/** The viewer's first name and their household, null outside of one. */
data class SharingSummary(val firstName: String?, val household: Household? = null) {
    /** How many others share the cellar, as the sharing row says. */
    val sharedWithCount: Int get() = household?.members.orEmpty().count { !it.isMe }
}
