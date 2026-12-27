package com.polyforms.vinarium.shared

import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

/** An [Instant] in a snapshot, as the server writes it. */
object InstantSerializer : KSerializer<Instant> {
    override val descriptor = PrimitiveSerialDescriptor("Instant", PrimitiveKind.STRING)
    override fun serialize(encoder: Encoder, value: Instant) = encoder.encodeString(value.toString())
    override fun deserialize(decoder: Decoder): Instant = Instant.parse(decoder.decodeString())
}

typealias Moment = @Serializable(with = InstantSerializer::class) Instant

/** A date of the API: a full timestamp, or a day alone. */
fun parseDate(text: String?): Instant? {
    if (text == null) return null
    return runCatching { OffsetDateTime.parse(text).toInstant() }.getOrNull()
        ?: runCatching { LocalDate.parse(text.take(10)).atStartOfDay(ZoneId.systemDefault()).toInstant() }.getOrNull()
}

/** As the server reads a date. */
val Instant.iso: String get() = truncatedTo(ChronoUnit.SECONDS).toString()

val Instant.day: LocalDate get() = atZone(ZoneId.systemDefault()).toLocalDate()

/** The order and separators a language gives to a set of fields; a unit test, which has no Android, brings its own. */
internal var bestPattern: (Locale, String) -> String = { locale, skeleton -> android.text.format.DateFormat.getBestDateTimePattern(locale, skeleton) }

/**
 * A date drawn from a skeleton ("dMMM"), without the full stop that closes an abbreviated month in some languages:
 * "18 déc". The one German writes after the day stays: "18. Dez".
 */
fun LocalDate.compact(skeleton: String, locale: Locale = Locale.getDefault()): String {
    val pattern = bestPattern(locale, skeleton)
    val month = Regex("M{3}|L{3}").find(pattern)?.value
    val text = DateTimeFormatter.ofPattern(pattern, locale).format(this)
    if (month == null) return text
    val name = DateTimeFormatter.ofPattern(month, locale).format(this)
    return if (name.endsWith(".")) text.replace(name, name.dropLast(1)) else text
}

/** "18 déc 2026". */
val LocalDate.compactDay: String get() = compact("dMMMy")

/** "18 décembre 2026", to be read out: "12 sept" would be heard as a number. */
val LocalDate.spokenDay: String get() = DateTimeFormatter.ofLocalizedDate(FormatStyle.LONG).withLocale(Locale.getDefault()).format(this)
