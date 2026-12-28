package com.polyforms.vinarium.shared

import androidx.compose.runtime.getValue
import java.text.NumberFormat
import java.util.Currency
import java.util.Locale
import kotlin.math.round

/**
 * Prices are stored and summed in euros everywhere; only the presentation is in the person's
 * currency, converted at display time and back when a price is typed (`Money.swift`). Wine prices are
 * estimates: the rates are bundled, not fetched, and a currency absent from them shows in euros.
 */
object Money {
    private val ratesPerEur = mapOf("EUR" to 1.0, "USD" to 1.08, "GBP" to 0.85, "JPY" to 170.0, "CHF" to 0.95, "CAD" to 1.47, "AUD" to 1.63)
    private val symbols = mapOf("EUR" to "€", "USD" to "$", "GBP" to "£", "JPY" to "¥", "CHF" to "CHF", "CAD" to "$", "AUD" to "$")

    /** The space before a trailing symbol; a formatted amount carries a non-breaking one. */
    private val gap = Regex("[\\s\\u00A0\\u202F]+(?=\\D+$)")

    private val currencyCode: String
        get() = runCatching { Currency.getInstance(Locale.getDefault()).currencyCode }.getOrNull()?.takeIf { it in ratesPerEur } ?: "EUR"
    private val rate: Double get() = ratesPerEur.getValue(currencyCode)

    /** "€", "$", "¥". */
    val symbol: String get() = symbols.getValue(currencyCode)

    /** `digits` overrides the currency's own number of decimals. */
    fun formatted(eur: Double, digits: Int? = null): String = currency(digits, digits).format(eur * rate)

    /** "18€": the rounded amount, its symbol against the figure. */
    fun glued(eur: Double): String = glue(formatted(eur, 0))

    /** A formatted amount without the space before its symbol. */
    fun glue(amount: String): String = amount.replace(gap, "")

    /**
     * [glued], in thousands once the figure gets long: "3,5k€", "$3.5k". A yen amount counts a
     * hundred times more and turns to thousands later.
     */
    fun short(eur: Double): String {
        val amount = eur * rate
        if (amount < if (rate >= 100) 100_000 else 1_000) return glued(eur)
        return currency(0, if (amount < 100_000) 1 else 0).format(amount / 1000)
            .replace(gap, "")
            .replace(Regex("\\d(?=\\D*$)")) { "${it.value}k" }
    }

    private fun currency(least: Int?, most: Int?): NumberFormat =
        NumberFormat.getCurrencyInstance(Locale.getDefault()).apply {
            currency = Currency.getInstance(currencyCode)
            val own = currency?.defaultFractionDigits ?: 2
            minimumFractionDigits = least ?: own
            maximumFractionDigits = most ?: own
        }

    /** An amount typed in the person's currency, back to euros for the server. */
    fun toEur(typed: Double): Double = typed / rate

    /** What an editable price field opens on: the amount with its cents when it has any. */
    fun editableText(eur: Double): String = decimalText(eur * rate)

    /** A number the person typed, comma or dot. */
    fun number(typed: String): Double? = typed.replace(',', '.').trim().ifEmpty { null }?.toDoubleOrNull()

    /** Without trailing zeros: "12.5", "350". */
    fun decimalText(value: Double): String =
        if (value == kotlin.math.round(value)) "%.0f".format(Locale.ROOT, value) else "%.2f".format(Locale.ROOT, value).removeSuffix("0")
}
