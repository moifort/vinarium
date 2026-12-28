package com.polyforms.vinarium.features.dashboard

import com.polyforms.vinarium.graphql.fragment.JournalEventFields
import com.polyforms.vinarium.graphql.type.JournalEventType
import com.polyforms.vinarium.shared.BeverageSubtype
import com.polyforms.vinarium.shared.BeverageType
import com.polyforms.vinarium.shared.BottlePlace
import com.polyforms.vinarium.shared.Moment
import com.polyforms.vinarium.shared.MovementCellar
import com.polyforms.vinarium.shared.Wine
import com.polyforms.vinarium.shared.WineColor
import com.polyforms.vinarium.shared.WineTint
import com.polyforms.vinarium.shared.bottle.BottleStyle
import com.polyforms.vinarium.shared.bottle.LabelFamily
import com.polyforms.vinarium.shared.bottle.LabelText
import com.polyforms.vinarium.shared.bottle.LabelTraits
import com.polyforms.vinarium.shared.parseDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale
import kotlinx.serialization.Serializable

/** One movement of a bottle, in or out of a cellar (`DashboardHistoryEvent`). */
@Serializable
data class HistoryEvent(
    val isEntry: Boolean,
    val date: Moment,
    val wineID: String,
    val name: String,
    val beverageType: BeverageType,
    val subtype: BeverageSubtype? = null,
    val color: WineColor? = null,
    val vintage: Int? = null,
    /** The slot, or the name of a cellar without slots. */
    val place: BottlePlace,
    /** The household member behind the move, null when it was the viewer. */
    val memberName: String? = null,
    val producer: String? = null,
    val labelFamily: LabelFamily? = null,
    /** The real label as the scan read it, absent for a wine never scanned. */
    val labelTraits: LabelTraits? = null,
    /** What one bottle cost, in euros. */
    val price: Double? = null,
    /** The cellar of the move, null when it was not recorded. */
    val cellar: MovementCellar? = null,
) {
    val style: BottleStyle get() = BottleStyle.of(wineID, beverageType, subtype, color, labelFamily, labelTraits, vintage)
    val labelText: LabelText get() = LabelText(Wine.overline(producer, name), name, vintage, null, null, style.kind)
    val tint: WineTint get() = WineTint.of(beverageType, subtype, color)
    val time: String get() = DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withLocale(Locale.getDefault()).format(date.atZone(ZoneId.systemDefault()))

    companion object {
        /** Null for a scan: nothing moved. */
        fun of(fields: JournalEventFields): HistoryEvent? {
            val isEntry = when (fields.type) {
                JournalEventType.IN -> true
                JournalEventType.OUT -> false
                else -> return null
            }
            return HistoryEvent(
                isEntry, parseDate(fields.date) ?: return null, fields.beverageId, fields.beverageName, BeverageType.of(fields.wineBeverageType), fields.wineSubtype?.let(BeverageSubtype::of),
                fields.wineColor?.let(WineColor::of), fields.wineVintage, BottlePlace.journal(fields.position, fields.hasSlot, fields.cellarName),
                if (fields.actor.isMine) null else fields.actor.displayName, fields.beverageProducer, LabelFamily.of(fields.wineLabelFamily.rawValue), LabelTraits.of(fields.wineLabelTraits?.labelTraitsFields), fields.winePrice,
            )
        }
    }
}
