package com.polyforms.vinarium.features.subscription

import com.polyforms.vinarium.shared.L

/** One plan as the wall draws it: the store's own name and price, never a figure written in the app. */
data class PremiumOffer(
    val id: String,
    val name: String,
    val displayPrice: String,
    val isYearly: Boolean,
    /** The yearly price spread over twelve months, in the store's currency. */
    val perMonth: String? = null,
) {
    companion object {
        /** The two plans as France sells them, for the previews and the captures. */
        val preview = listOf(
            PremiumOffer("yearly", "Premium annuel", "34,99 €", isYearly = true, perMonth = "2,92 €"),
            PremiumOffer("monthly", "Premium mensuel", "4,99 €", isYearly = false),
        )
    }
}

/** Why the offer came up: only its headline changes. */
enum class PremiumTrigger(val analyticsName: String) {
    SCAN_ALLOWANCE_SPENT("scan_allowance_spent"), DISCOVER("discover"), MORE_CELLARS("more_cellars"), SEVERAL_BOTTLES("several_bottles");

    val title: String
        get() = when (this) {
            SCAN_ALLOWANCE_SPENT -> L("Scans épuisés")
            DISCOVER -> L("Vinarium Premium")
            MORE_CELLARS -> L("Plusieurs caves")
            SEVERAL_BOTTLES -> L("Plusieurs bouteilles")
        }

    val message: String
        get() = when (this) {
            SCAN_ALLOWANCE_SPENT -> L("Tous vos scans ont été utilisés. Passez en Premium pour scanner sans limite.")
            DISCOVER -> L("Le scan d’étiquette reconnaît vos bouteilles et enrichit leur fiche. Passez en Premium pour scanner sans limite.")
            MORE_CELLARS -> L("Une cave par meuble ou par pièce. Passez en Premium pour ajouter des caves.")
            SEVERAL_BOTTLES -> L("Une photo de l’étagère et chaque bouteille est reconnue. Passez en Premium pour ajouter plusieurs vins d’un coup.")
        }
}

object SubscriptionLinks {
    const val TERMS = "https://play.google.com/about/play-terms/"
    const val PRIVACY = "https://vinarium.polyforms.co/privacy.html"
}
