package com.polyforms.vinarium.shared

import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight

/** The label faces as Compose sets them: free fonts of the same drawing as iOS's own (`Face`). */
object Fonts {
    /** `design: .serif`, New York on iOS. */
    val serif by lazy {
        FontFamily(asset("serif", FontWeight.Normal), asset("serif_semibold", FontWeight.SemiBold), asset("serif_bold", FontWeight.Bold))
    }

    /** `design: .rounded`. */
    val rounded by lazy { FontFamily(asset("rounded_semibold", FontWeight.SemiBold), asset("rounded_bold", FontWeight.Bold)) }
    val didot by lazy { FontFamily(asset("didot", FontWeight.Normal), asset("didot_italic", FontWeight.Normal, FontStyle.Italic)) }
    val georgia by lazy { FontFamily(asset("georgia", FontWeight.Normal), asset("georgia_italic", FontWeight.Normal, FontStyle.Italic)) }

    private fun asset(name: String, weight: FontWeight, style: FontStyle = FontStyle.Normal) =
        Font("fonts/$name.ttf", AppContext.get().assets, weight, style)
}
