package com.polyforms.vinarium.shared

import android.content.Context
import android.icu.text.PluralRules
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import java.util.Locale

/**
 * The app's copy, looked up by the French text the iOS code writes: `L("Alcools")` is
 * `String(localized: "Alcools")`. The table is generated from the iOS catalogue
 * (`bun scripts/android-strings.ts`), so both apps say the same thing in the same words.
 */
object Strings {
    private const val SOURCE = "fr"
    private const val FALLBACK = "en"
    val languages = setOf(SOURCE, FALLBACK, "de", "es", "it", "ja", "pt")

    private var table: Map<String, JsonObject> = emptyMap()
    private val integerSpecifier = Regex("%(\\d+\\$)?ll?d")
    private val objectSpecifier = Regex("%(\\d+\\$)?@")

    /** The language the app speaks: the phone's when it is served, English otherwise. */
    val appLanguage: String get() = languageFor(Locale.getDefault())

    fun languageFor(locale: Locale): String = locale.language.takeIf { it in languages } ?: FALLBACK

    /** The iOS catalogue, then the few strings only Android says, kept by hand. */
    fun load(context: Context) {
        fun read(name: String) = parse(context.assets.open(name).bufferedReader().use { it.readText() })
        table = read("strings.json") + read("strings.android.json")
    }

    fun parse(text: String): Map<String, JsonObject> =
        Json.parseToJsonElement(text).jsonObject.mapValues { it.value.jsonObject }

    fun format(key: String, args: Array<out Any?>): String {
        val language = appLanguage
        return render(table[key], key, language, Locale.getDefault(), args) { count ->
            PluralRules.forLocale(Locale.forLanguageTag(language)).select(count.toDouble())
        }
    }

    /** One entry of the table in a language; the French key itself when nothing is written. */
    fun render(
        entry: JsonObject?,
        key: String,
        language: String,
        locale: Locale,
        args: Array<out Any?>,
        category: (Long) -> String,
    ): String {
        val pattern = when (val rendering = entry?.get(language) ?: entry?.get(SOURCE)) {
            is JsonPrimitive -> rendering.content
            is JsonObject -> {
                val count = (args.firstOrNull { it is Number } as Number?)?.toLong()
                val form = rendering[count?.let(category) ?: "other"] ?: rendering["other"]
                (form as? JsonPrimitive)?.content ?: key
            }
            else -> key
        }
        return if (args.isEmpty()) pattern.replace("%%", "%") else apply(pattern, locale, args)
    }

    /**
     * Swift's specifiers in Java's words: `%lld` → `%,d`, `%@` → `%s`, positions kept. Thousands
     * are grouped as `String(localized:)` does; a year is passed as a string (`%@`).
     */
    private fun apply(pattern: String, locale: Locale, args: Array<out Any?>): String {
        val java = pattern
            .replace(integerSpecifier) { "%${it.groupValues[1]},d" }
            .replace(objectSpecifier) { "%${it.groupValues[1]}s" }
        return String.format(locale, java, *args)
    }
}

/** `String(localized:)`: the copy for a French key, with Swift-style arguments. */
fun L(key: String, vararg args: Any?): String = Strings.format(key, args)
