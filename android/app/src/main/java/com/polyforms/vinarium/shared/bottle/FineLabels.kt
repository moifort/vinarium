package com.polyforms.vinarium.shared.bottle

import android.graphics.PointF
import android.graphics.RectF
import kotlin.math.min
import kotlin.math.atan2

/**
 * The paper label of a drawn bottle, in the house style of the wine's family (`BottleLabel.swift`),
 * in label units: the fine mentions only read at large sizes, the layout and type carry the rest.
 */
internal object FineLabels {
    /** Draws the label of `look` in `rect`, laid flat. */
    fun draw(look: LabelLook, text: LabelText, rect: RectF, pen: LabelPen) {
        // A Burgundy is titled by its appellation: it makes its own way through the name.
        val words = if (look.family == LabelFamily.BURGUNDY) text else text.shortened
        when (look.family) {
            LabelFamily.CHATEAU -> chateau(look, words, rect, pen)
            LabelFamily.BURGUNDY -> burgundy(look, words, rect, pen)
            LabelFamily.CHAMPAGNE -> champagne(look, words, rect, pen)
            LabelFamily.PROVENCE -> provence(look, words, rect, pen)
            LabelFamily.SOUTH -> south(look, words, rect, pen)
            LabelFamily.ALSACE -> alsace(look, words, rect, pen)
            LabelFamily.SWEET -> sweet(look, words, rect, pen)
            LabelFamily.NATURAL -> natural(look, words, rect, pen)
            LabelFamily.ITALY -> italy(look, words, rect, pen)
            LabelFamily.SPIRIT -> spirit(look, words, rect, pen)
            LabelFamily.LOIRE -> loire(look, words, rect, pen)
            LabelFamily.RHONE -> rhone(look, words, rect, pen)
            LabelFamily.SPAIN -> spain(look, words, rect, pen)
            LabelFamily.PORTUGAL -> portugal(look, words, rect, pen)
            LabelFamily.GERMANY -> germany(look, words, rect, pen)
            LabelFamily.NEW_WORLD -> newWorld(look, words, rect, pen)
            LabelFamily.SPARKLING -> sparkling(look, words, rect, pen)
        }
    }

    private fun chateau(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        if (v.framed) {
            pen.stroke(path(r.inset(3f)), accent, 0.7f)
            pen.stroke(path(r.inset(4.6f)), accent, 0.3f)
        }
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.bottom - 16f, width = r.width(), height = 9f)), accent) }
        when (v.emblem) {
        Emblem.CASTLE -> { pen.castle(cx = cx, y = r.top + 12f, ink = ink, paper = Ink.of(v.paper)) }
        Emblem.CREST -> { pen.crest(cx = cx, y = r.top + 11f, ink = ink, scale = 1.1f) }
        else -> Unit
        }
        val (kicker, title) = t.chateauTitle
        var y = if (v.emblem == Emblem.NONE) r.top + 22f else r.top + 38f
        kicker?.let { kicker ->
            pen.write(kicker.uppercase(), Face.COPPERPLATE_BOLD, 3.4f, ink, tracking = 0.9f, x = cx, y = y, maxWidth = r.width() - 12f)
        }
        y += 11f
        val (lines, size) = pen.wrap(title, Face.DIDOT_BOLD, from = 10f, to = 6f, width = r.width() - 12f, lines = 2)
        lines.forEachIndexed { i, line ->
            pen.write(line, Face.DIDOT_BOLD, size, ink, x = cx, y = y + i * size * 1.02f, maxWidth = r.width() - 12f)
        }
        y += (lines.size - 1) * size * 1.02f
        t.classification?.let { classification ->
            pen.write(classification, Face.BASKERVILLE_ITALIC, 3.1f, accent, x = cx, y = y + 7f, maxWidth = r.width() - 14f)
            y += 3f
        }
        pen.fill(path(box(x = cx - 9f, y = y + 7.5f, width = 18f, height = 0.5f)), accent)
        t.appellation?.let { appellation ->
            pen.write(appellation.uppercase(), Face.COPPERPLATE_BOLD, 2.9f, ink, tracking = 0.5f, x = cx, y = y + 14f, maxWidth = r.width() - 14f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 7f, ink, x = cx, y = r.bottom - (if (v.banded) 20f else 13f))
        }
    }

    private fun burgundy(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        // A band across the top carries the producer in the paper's colour.
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.top, width = r.width(), height = 15f)), accent) }
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.SYSTEM_SEMIBOLD, 3f, if (v.banded) Ink.of(v.paper) else ink, tracking = 0.8f, x = cx, y = r.top + 11f, maxWidth = r.width() - 14f)
        }
        if (!v.banded) {
            pen.fill(path(box(x = r.left + 8f, y = r.top + 15f, width = r.width() - 16f, height = 0.4f)), ink.opacity(0.6f))
        }
        // The appellation in title and the climat under it in italics, when the name
        // starts with the appellation ("Meursault" / "1er Cru Les Charmes").
        var title = t.name
        var climat = t.appellation?.let { if (t.name.holds(it)) null else it }
        t.appellation?.takeIf { t.name.startsWith(it, ignoreCase = true) }?.let { appellation ->
            val rest = t.name.drop(appellation.length).trim()
            title = appellation
            climat = rest.ifEmpty { null }
        }
        val (lines, size) = pen.wrap(title.uppercase(), Face.BASKERVILLE_BOLD, from = 7.6f, to = 4.4f, width = r.width() - 12f, lines = 3)
        val lineHeight = size * 1.15f
        val block = lines.size * lineHeight + (if (climat == null) 0f else 8f)
        var y = r.top + 15f + (r.height() - 36f - block) / 2f + size
        for (line in lines) {
            pen.write(line, Face.BASKERVILLE_BOLD, size, ink, tracking = 0.3f, x = cx, y = y, maxWidth = r.width() - 12f)
            y += lineHeight
        }
        climat?.let { climat ->
            pen.write(climat, Face.BASKERVILLE_ITALIC, 5.2f, accent, x = cx, y = y + 3f, maxWidth = r.width() - 12f)
        }
        pen.fill(path(box(x = r.left + 8f, y = r.bottom - 21f, width = r.width() - 16f, height = 0.4f)), ink.opacity(0.6f))
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.BASKERVILLE_BOLD, 6f, ink, x = r.left + 8f, y = r.bottom - 10f, align = Align.LEADING)
        }
        t.classification?.let { classification ->
            pen.write(classification.uppercase(), Face.SYSTEM_SEMIBOLD, 2.2f, accent, tracking = 0.5f, x = r.right - 8f, y = r.bottom - 10.5f, align = Align.TRAILING, maxWidth = r.width() / 2f - 6f)
        }
        if (v.emblem == Emblem.CREST) { pen.crest(cx = cx, y = r.bottom - 17f, ink = accent, scale = 0.7f) }
    }

    private fun champagne(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val shield = path { p ->
            p.move(to = PointF(r.left + 7f, r.top + 4f))
            p.addLine(to = PointF(r.right - 7f, r.top + 4f))
            p.addLine(to = PointF(r.right - 7f, r.bottom - 30f))
            p.addQuadCurve(to = PointF(cx, r.bottom - 3f), control = PointF(r.right - 7f, r.bottom - 10f))
            p.addQuadCurve(to = PointF(r.left + 7f, r.bottom - 30f), control = PointF(r.left + 7f, r.bottom - 10f))
            p.close()
        }
        pen.paper(shield, bounds = r, v)
        // A band across the shield behind the house's name.
        if (v.banded) {
            var band = pen
            band = band.clip(shield)
            band.fill(path(box(x = r.left, y = r.top + 27.5f, width = r.width(), height = 7.5f)), ink)
        }
        pen.stroke(shield, ink, 0.8f)
        val inner = shield.scaled(0.9f, cx, r.centerY())
        pen.stroke(inner, ink, 0.3f)
        t.appellation?.let { appellation ->
            pen.write(appellation.uppercase(), Face.COPPERPLATE_BOLD, 2.6f, ink, tracking = 1.1f, x = cx, y = r.top + 17f, maxWidth = r.width() - 24f)
        }
        if (v.emblem == Emblem.CREST) {
            pen.crest(cx = cx, y = r.top + 19f, ink = ink, scale = 0.45f)
        } else {
            pen.diamond(cx, r.top + 21.5f, 1f, ink)
        }
        val (kicker, title) = t.producer?.let { it to t.name } ?: (t.name to null)
        pen.write(kicker.uppercase(), Face.COPPERPLATE_BOLD, 4.4f, if (v.banded) Ink.of(v.paper) else ink, tracking = 0.4f, x = cx, y = r.top + 33f, maxWidth = r.width() - 20f)
        title?.let { title ->
            val (lines, size) = pen.wrap(title, Face.DIDOT_ITALIC, from = 6f, to = 4.2f, width = r.width() - 22f, lines = 2)
            lines.forEachIndexed { i, line ->
                pen.write(line, Face.DIDOT_ITALIC, size, ink, x = cx, y = r.top + 45f + i * size * 1.1f, maxWidth = r.width() - 22f)
            }
        }
        t.classification?.let { classification ->
            pen.write(classification, Face.BASKERVILLE_ITALIC, 2.6f, ink.opacity(0.85f), x = cx, y = r.top + 62f, maxWidth = r.width() - 26f)
        }
    }

    private fun provence(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        pen.fill(path(r), Ink.of(v.paper).opacity(0.82f))
        if (v.framed) { pen.stroke(path(r.inset(2f)), ink.opacity(0.5f), 0.3f) }
        // Three stripes of the sea in place of the sun.
        if (v.banded) {
            for (i in 0 until 3) {
                pen.fill(path(box(x = r.left + 6f, y = r.top + 6f + i * 4f, width = r.width() - 12f, height = 2.2f)), Ink.of(v.mark))
            }
        } else {
            pen.fill(oval(box(x = cx - 7.5f, y = r.top + 5f, width = 15f, height = 15f)), Ink.of(v.mark))
        }
        pen.fill(path(box(x = r.left + 4f, y = r.top + 18f, width = r.width() - 8f, height = 0.4f)), ink.opacity(0.5f))
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.FUTURA_MEDIUM, 2.5f, ink, tracking = 0.9f, x = cx, y = r.top + 27f, maxWidth = r.width() - 8f)
        }
        val (lines, size) = pen.wrap(t.name, Face.FUTURA_MEDIUM, from = 7.5f, to = 4.6f, width = r.width() - 8f, lines = 2)
        lines.forEachIndexed { i, line ->
            pen.write(line, Face.FUTURA_MEDIUM, size, ink, tracking = 0.2f, x = cx, y = r.top + 37f + i * size * 1.1f, maxWidth = r.width() - 8f)
        }
        t.appellation?.takeIf { !t.name.holds(it) }?.let { appellation ->
            pen.write(appellation, Face.SNELL_ROUNDHAND, 5.6f, ink, x = cx, y = r.top + 46f + (lines.size - 1) * size, maxWidth = r.width() - 8f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.FUTURA_MEDIUM, 3.4f, ink, tracking = 0.6f, x = cx, y = r.bottom - 6f)
        }
    }

    private fun south(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val stamp = Ink.of(v.mark)
        pen.paper(r, v)
        for (i in 0 until 14) {
            pen.fill(path(box(x = r.left, y = r.top + 4f + i * 7f, width = r.width(), height = 0.25f)), ink.opacity(0.06f))
        }
        // A band of the stamp's colour down the left edge.
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.top, width = 4f, height = r.height())), stamp) }
        t.producer?.let { producer ->
            pen.write(producer, Face.BASKERVILLE_ITALIC, 3.8f, ink, x = cx, y = r.top + 13f, maxWidth = r.width() - 10f)
        }
        if (v.emblem == Emblem.CREST) {
            pen.crest(cx = cx, y = r.top + 15.5f, ink = ink, scale = 0.45f)
        } else {
            pen.diamond(cx - 10f, r.top + 19f, 0.9f, ink)
            pen.diamond(cx, r.top + 19f, 1.2f, ink)
            pen.diamond(cx + 10f, r.top + 19f, 0.9f, ink)
        }
        val (lines, size) = pen.wrap(t.name.uppercase(), Face.COPPERPLATE_BOLD, from = 8.2f, to = 4.6f, width = r.width() - 10f, lines = 3)
        var y = r.top + 36f - (lines.size - 1) * size * 0.5f
        for (line in lines) {
            pen.write(line, Face.COPPERPLATE_BOLD, size, ink, tracking = 0.2f, x = cx, y = y, maxWidth = r.width() - 10f)
            y += size * 1.05f
        }
        t.appellation?.takeIf { !t.name.holds(it) }?.let { appellation ->
            pen.write(appellation.uppercase(), Face.SYSTEM_SEMIBOLD, 2f, ink.opacity(0.75f), tracking = 0.4f, x = cx, y = y + 2f, maxWidth = r.width() - 12f)
        }
        val center = PointF(cx + 14f, r.bottom - 20f)
        pen.stroke(oval(box(x = center.x - 10f, y = center.y - 10f, width = 20f, height = 20f)), stamp, 0.9f)
        pen.stroke(oval(box(x = center.x - 8.2f, y = center.y - 8.2f, width = 16.4f, height = 16.4f)), stamp, 0.35f)
        val vintage = t.vintage
        if (vintage != null) {
            pen.write(vintage.toString(), Face.COPPERPLATE_BOLD, 5.4f, stamp, x = center.x, y = center.y + 2.2f, maxWidth = 15f)
        } else {
            pen.diamond(center.x, center.y, 1.6f, stamp)
        }
        t.classification?.let { classification ->
            pen.write(classification, Face.BASKERVILLE_ITALIC, 2.6f, ink.opacity(0.8f), x = r.left + 8f, y = r.bottom - 14.5f, align = Align.LEADING, maxWidth = 24f)
        }
    }

    private fun alsace(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val band = Ink.of(v.mark)
        pen.paper(r, v)
        pen.fill(path(box(x = r.left, y = r.top, width = r.width(), height = 11f)), band)
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.SYSTEM_BOLD, 2.4f, Ink.WHITE, tracking = 0.6f, x = cx, y = r.top + 7.2f, maxWidth = r.width() - 6f)
        }
        if (v.emblem == Emblem.CREST) { pen.crest(cx = cx, y = r.top + 13f, ink = band, scale = 0.5f) }
        t.appellation?.let { appellation ->
            pen.write(appellation.uppercase(), Face.COPPERPLATE_BOLD, 2.6f, band, tracking = 1f, x = cx, y = r.top + (if (v.emblem == Emblem.CREST) 25f else 20f), maxWidth = r.width() - 6f)
        }
        val (lines, size) = pen.wrap(t.name, Face.DIDOT_BOLD_ITALIC, from = 7.4f, to = 4.2f, width = r.width() - 6f, lines = 3)
        var y = r.top + 36f - (lines.size - 1) * size * 0.55f
        for (line in lines) {
            pen.write(line, Face.DIDOT_BOLD_ITALIC, size, ink, x = cx, y = y, maxWidth = r.width() - 6f)
            y += size * 1.1f
        }
        t.classification?.let { classification ->
            pen.write(classification.uppercase(), Face.SYSTEM_BOLD, 2.4f, band, tracking = 0.8f, x = cx, y = y + 3f, maxWidth = r.width() - 6f)
        }
        // A second band at the foot carries the vintage.
        if (v.banded) {
            pen.fill(path(box(x = r.left, y = r.bottom - 13f, width = r.width(), height = 13f)), band)
            t.vintage?.let { vintage ->
                pen.write(vintage.toString(), Face.DIDOT_BOLD, 5f, Ink.WHITE, x = cx, y = r.bottom - 4.6f)
            }
        } else {
            pen.fill(path(box(x = cx - 6f, y = r.bottom - 19f, width = 12f, height = 0.4f)), band)
            t.vintage?.let { vintage ->
                pen.write(vintage.toString(), Face.DIDOT_BOLD, 5f, ink, x = cx, y = r.bottom - 9f)
            }
        }
    }

    private fun sweet(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        pen.stroke(rounded(r.inset(3f), cornerRadius = 3f), accent, 0.6f)
        for (corner in listOf(PointF(r.left + 3f, r.top + 3f), PointF(r.right - 3f, r.top + 3f), PointF(r.left + 3f, r.bottom - 3f), PointF(r.right - 3f, r.bottom - 3f))) {
            pen.fill(oval(box(x = corner.x - 1.6f, y = corner.y - 1.6f, width = 3.2f, height = 3.2f)), accent)
        }
        // A crest over the name, a band at the foot under the vintage.
        if (v.emblem == Emblem.CREST) { pen.crest(cx = cx, y = r.top + 7f, ink = accent, scale = 0.6f) }
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.bottom - 21f, width = r.width(), height = 11f)), accent) }
        val (kicker, title) = t.chateauTitle
        kicker?.let { kicker ->
            pen.write(kicker.uppercase(), Face.COPPERPLATE_BOLD, 3.2f, ink, tracking = 1f, x = cx, y = r.top + 22f, maxWidth = r.width() - 12f)
        }
        val (lines, size) = pen.wrap(title, Face.SNELL_ROUNDHAND, from = 12f, to = 7f, width = r.width() - 10f, lines = 2)
        var y = r.top + 43f - (lines.size - 1) * size * 0.45f
        for (line in lines) {
            pen.write(line, Face.SNELL_ROUNDHAND, size, ink, x = cx, y = y, maxWidth = r.width() - 10f)
            y += size * 0.9f
        }
        pen.fill(path(box(x = cx - 10f, y = r.top + 50f, width = 20f, height = 0.5f)), accent)
        t.appellation?.let { appellation ->
            pen.write(appellation.uppercase(), Face.COPPERPLATE_BOLD, 3.6f, accent, tracking = 0.8f, x = cx, y = r.top + 59f, maxWidth = r.width() - 12f)
        }
        t.classification?.let { classification ->
            pen.write(classification, Face.BASKERVILLE_ITALIC, 2.7f, ink.opacity(0.8f), x = cx, y = r.top + 65f, maxWidth = r.width() - 12f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 7f, if (v.banded) Ink.of(v.paper) else ink, x = cx, y = r.bottom - 14f)
        }
    }

    private fun natural(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val ink = Ink.of(v.ink)
        pen.paper(r, v)
        var inside = pen
        inside = inside.clip(path(r))
        // Three upright stripes in place of the disc.
        if (v.banded) {
            for (i in 0 until 3) {
                inside.fill(path(box(x = r.right - 17f + i * 5f, y = r.top, width = 3f, height = 46f)), Ink.of(v.mark))
            }
        } else {
            inside.fill(oval(box(x = r.right - 28f, y = r.top + 6f, width = 40f, height = 40f)), Ink.of(v.mark))
        }
        t.producer?.let { producer ->
            pen.write(producer.lowercase(), Face.FUTURA_MEDIUM, 3f, ink, x = r.left + 7f, y = r.top + 12f, align = Align.LEADING, maxWidth = r.width() - 30f)
        }
        val (lines, size) = pen.wrap(t.name, Face.FUTURA_HEAVY, from = 11f, to = 6f, width = r.width() - 12f, lines = 3)
        var y = r.top + 58f - (lines.size - 1) * size * 0.95f
        for (line in lines) {
            pen.write(line, Face.FUTURA_HEAVY, size, ink, tracking = -0.4f, x = r.left + 6f, y = y, align = Align.LEADING, maxWidth = r.width() - 12f)
            y += size * 0.95f
        }
        t.appellation?.let { appellation ->
            pen.write(appellation.lowercase(), Face.FUTURA_MEDIUM, 2.6f, ink, tracking = 0.3f, x = r.left + 7f, y = r.bottom - 9f, align = Align.LEADING, maxWidth = r.width() - 28f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.FUTURA_BOLD, 3.6f, ink, x = r.right - 7f, y = r.bottom - 9f, align = Align.TRAILING)
        }
    }

    private fun italy(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        // A castello in place of the crest; a band at the foot under the vintage.
        if (v.emblem == Emblem.CASTLE) {
            pen.castle(cx = cx, y = r.top + 7f, ink = accent, paper = Ink.of(v.paper))
        } else {
            pen.crest(cx = cx, y = r.top + 8f, ink = accent, scale = 1.1f)
        }
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.bottom - 18f, width = r.width(), height = 11f)), accent) }
        var (lines, size) = pen.wrap(t.name.uppercase(), Face.DIDOT_BOLD, from = 9f, to = 4.6f, width = r.width() - 10f, lines = 2)
        // Two lines set smaller, so the first clears the crest.
        if (lines.size > 1) {
            val again = pen.wrap(t.name.uppercase(), Face.DIDOT_BOLD, from = 7f, to = 4.6f, width = r.width() - 10f, lines = 2)
            lines = again.first
            size = again.second
        }
        var y = r.top + 36f - (lines.size - 1) * size * 0.6f
        for (line in lines) {
            pen.write(line, Face.DIDOT_BOLD, size, ink, tracking = 0.6f, x = cx, y = y, maxWidth = r.width() - 10f)
            y += size * 1.1f
        }
        val appellation = t.appellation?.takeIf { !t.name.holds(it) }
        if (appellation != null) {
            pen.write(appellation.uppercase(), Face.SYSTEM_REGULAR, 1.8f, ink.opacity(0.75f), tracking = 0.3f, x = cx, y = r.top + 43f, maxWidth = r.width() - 10f)
        } else if (t.classification != null) {
            pen.write(t.classification.uppercase(), Face.SYSTEM_REGULAR, 1.8f, ink.opacity(0.75f), tracking = 0.3f, x = cx, y = r.top + 43f, maxWidth = r.width() - 10f)
        }
        pen.fill(path(box(x = cx - 12f, y = r.top + 47f, width = 24f, height = 0.4f)), accent)
        t.producer?.let { producer ->
            pen.write(producer, Face.BASKERVILLE_ITALIC, 4f, ink, x = cx, y = r.top + 56f, maxWidth = r.width() - 10f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 5.4f, if (v.banded) Ink.of(v.paper) else accent, x = cx, y = r.bottom - 11f)
        }
    }

    private fun spirit(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        pen.paper(r, v)
        if (v.framed) { pen.stroke(path(r.inset(4f)), ink, 0.5f) }
        // A band carries the kind in the paper's colour; a crest over it.
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.top + 11.5f, width = r.width(), height = 9f)), ink) }
        if (v.emblem == Emblem.CREST) { pen.crest(cx = cx, y = r.top + 4f, ink = ink, scale = 0.5f) }
        t.kind?.let { kind ->
            pen.write(kind.uppercase(), Face.COPPERPLATE_BOLD, 3f, if (v.banded) Ink.of(v.paper) else ink, tracking = 1.2f, x = cx, y = r.top + 18f, maxWidth = r.width() - 14f)
        }
        pen.fill(path(box(x = cx - 14f, y = r.top + 22f, width = 28f, height = 0.4f)), ink)
        val (title, subtitle) = t.producer?.let { it to t.name } ?: (t.name to null)
        val (lines, size) = pen.wrap(title.uppercase(), Face.DIDOT_BOLD, from = 8f, to = 4.8f, width = r.width() - 14f, lines = 2)
        var y = r.top + 42f - (lines.size - 1) * size * 0.6f
        for (line in lines) {
            pen.write(line, Face.DIDOT_BOLD, size, ink, tracking = 0.4f, x = cx, y = y, maxWidth = r.width() - 14f)
            y += size * 1.1f
        }
        subtitle?.let { subtitle ->
            val (sub, subSize) = pen.wrap(subtitle, Face.BASKERVILLE_ITALIC, from = 3.6f, to = 2.6f, width = r.width() - 14f, lines = 2)
            sub.forEachIndexed { i, line ->
                pen.write(line, Face.BASKERVILLE_ITALIC, subSize, ink, x = cx, y = y + 2.5f + i * subSize * 1.2f, maxWidth = r.width() - 14f)
            }
        }
        val center = PointF(cx, r.top + 80f)
        pen.stroke(oval(box(x = center.x - 11f, y = center.y - 11f, width = 22f, height = 22f)), ink, 0.6f)
        val vintage = t.vintage
        if (vintage != null) {
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 5.6f, ink, x = center.x, y = center.y + 2f, maxWidth = 19f)
        } else {
            pen.diamond(center.x, center.y, 2f, ink)
        }
    }

    // Loire: an Optima label set flush left, the river running across its foot.
    private fun loire(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        val river = Ink.of(v.mark)
        val left = r.left + 7f
        pen.paper(r, v)
        if (v.emblem == Emblem.CREST) { pen.crest(cx = left + 3f, y = r.top + 6f, ink = ink, scale = 0.55f) }
        val textLeft = if (v.emblem == Emblem.CREST) left + 9f else left
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.OPTIMA, 2.8f, ink, tracking = 0.9f, x = textLeft, y = r.top + 12f, align = Align.LEADING, maxWidth = r.right - 7f - textLeft)
        }
        if (v.framed) { pen.fill(path(box(x = left, y = r.top + 15.5f, width = r.width() - 14f, height = 0.35f)), ink.opacity(0.5f)) }
        val (lines, size) = pen.wrap(t.name, Face.OPTIMA, from = 9f, to = 5f, width = r.width() - 14f, lines = 3)
        var y = r.top + 22f + size
        for (line in lines) {
            pen.write(line, Face.OPTIMA, size, ink, x = left, y = y, align = Align.LEADING, maxWidth = r.width() - 14f)
            y += size * 1.08f
        }
        t.appellation?.takeIf { !t.name.holds(it) }?.let { appellation ->
            pen.write(appellation, Face.BASKERVILLE_ITALIC, 3.8f, accent, x = left, y = y + 1.5f, align = Align.LEADING, maxWidth = r.width() - 14f)
            y += 5f
        }
        t.classification?.let { classification ->
            pen.write(classification.uppercase(), Face.OPTIMA, 2.3f, accent, tracking = 0.6f, x = left, y = y + 2.5f, align = Align.LEADING, maxWidth = r.width() - 14f)
        }
        val y0 = r.bottom - 25f
        var water = pen
        water = water.clip(path(r))
        if (v.banded) {
            var band = wave(from = r.left - 4f, to = r.right + 6f, y = y0, amplitude = 1.6f, length = 12f)
            band.addLine(to = PointF(r.right + 6f, y0 + 7f))
            band.addLine(to = PointF(r.left - 4f, y0 + 7f))
            band.closeSubpath()
            water.fill(band, river)
        } else {
            for (i in 0 until 3) {
                val line = wave(from = r.left - 4f - i * 3f, to = r.right + 6f, y = y0 + i * 3.2f, amplitude = 1.4f, length = 12f)
                water.stroke(line, river, 0.5f)
            }
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.OPTIMA_BOLD, 5f, ink, x = r.right - 7f, y = r.bottom - 7f, align = Align.TRAILING)
        }
    }

    // Rhône: an arched label under the crossed keys of the popes, set in Cochin.
    private fun rhone(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        fun arch(d: Float) = path { p ->
                p.move(to = PointF(r.left + d, r.bottom - d))
                p.addLine(to = PointF(r.left + d, r.top + 16f + d))
                p.addQuadCurve(to = PointF(r.right - d, r.top + 16f + d), control = PointF(cx, r.top - 14f + d * 1.6f))
                p.addLine(to = PointF(r.right - d, r.bottom - d))
                p.close()
        }
        pen.paper(arch(0f), bounds = r, v)
        if (v.framed) { pen.stroke(arch(3f), accent, 0.4f) }
        if (v.emblem == Emblem.CREST) {
            pen.crest(cx = cx, y = r.top + 9f, ink = accent, scale = 1f)
        } else {
            pen.keys(cx = cx, y = r.top + 22f, ink = accent, scale = 0.85f)
        }
        t.producer?.let { producer ->
            pen.write(producer, Face.COCHIN_ITALIC, 3.6f, ink, x = cx, y = r.top + 37f, maxWidth = r.width() - 12f)
        }
        val (lines, size) = pen.wrap(t.name.uppercase(), Face.COCHIN_BOLD, from = 8f, to = 4.4f, width = r.width() - 12f, lines = 2)
        var y = r.top + 46f
        for (line in lines) {
            pen.write(line, Face.COCHIN_BOLD, size, ink, tracking = 0.4f, x = cx, y = y, maxWidth = r.width() - 12f)
            y += size * 1.08f
        }
        t.appellation?.takeIf { !t.name.holds(it) }?.let { appellation ->
            if (v.banded) { pen.fill(path(box(x = r.left, y = y - 2f, width = r.width(), height = 7f)), accent) }
            pen.write(appellation.uppercase(), Face.COPPERPLATE_BOLD, 2.6f, if (v.banded) Ink.of(v.paper) else accent, tracking = 1f, x = cx, y = y + 2.9f, maxWidth = r.width() - 12f)
            y += 6f
        }
        t.classification?.let { classification ->
            pen.write(classification, Face.BASKERVILLE_ITALIC, 2.6f, ink.opacity(0.8f), x = cx, y = y + 4f, maxWidth = r.width() - 12f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.COCHIN_BOLD, 6f, ink, x = cx, y = r.bottom - 9f)
            pen.fill(path(box(x = cx - 18f, y = r.bottom - 11f, width = 8f, height = 0.35f)), accent)
            pen.fill(path(box(x = cx + 10f, y = r.bottom - 11f, width = 8f, height = 0.35f)), accent)
        }
    }

    // Spain: a framed label, the ageing on a band.
    private fun spain(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        val paper = Ink.of(v.paper)
        pen.paper(r, v)
        if (v.framed) {
            pen.stroke(path(r.inset(2f)), accent, 0.8f)
            pen.stroke(path(r.inset(3.6f)), accent, 0.3f)
            for (corner in listOf(PointF(r.left + 3.6f, r.top + 3.6f), PointF(r.right - 3.6f, r.top + 3.6f), PointF(r.left + 3.6f, r.bottom - 3.6f), PointF(r.right - 3.6f, r.bottom - 3.6f))) {
                pen.diamond(corner.x, corner.y, 1.6f, accent)
            }
        }
        if (v.emblem == Emblem.CREST) { pen.crest(cx = cx, y = r.top + 9f, ink = accent, scale = 0.9f) }
        var y = if (v.emblem == Emblem.CREST) r.top + 31f else r.top + 17f
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.COPPERPLATE_BOLD, 3f, ink, tracking = 0.8f, x = cx, y = y, maxWidth = r.width() - 12f)
        }
        val (lines, size) = pen.wrap(t.name, Face.DIDOT_BOLD, from = 9f, to = 5f, width = r.width() - 12f, lines = 2)
        y += 4f + size
        for (line in lines) {
            pen.write(line, Face.DIDOT_BOLD, size, ink, x = cx, y = y, maxWidth = r.width() - 12f)
            y += size * 1.05f
        }
        (t.classification ?: t.appellation)?.let { onBand ->
            pen.fill(path(box(x = r.left, y = y - 2f, width = r.width(), height = 8.5f)), accent)
            pen.write(onBand.uppercase(), Face.COPPERPLATE_BOLD, 3.2f, paper, tracking = 1f, x = cx, y = y + 4.1f, maxWidth = r.width() - 10f)
        }
        val appellation = t.appellation
        if (t.classification != null && appellation != null) {
            pen.write(appellation, Face.BASKERVILLE_ITALIC, 3.4f, ink, x = cx, y = y + 13f, maxWidth = r.width() - 12f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 7f, ink, x = cx, y = r.bottom - 12f)
        }
    }

    // Portugal: a frieze of azulejos over a Cochin label.
    private fun portugal(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        val blue = Ink.of(v.mark)
        pen.paper(r, v)
        val side = r.width() / 6f
        val rows = if (v.banded) 2 else 1
        pen.azulejos(r, top = r.top, rows = rows, side = side, blue = blue)
        if (v.framed) { pen.azulejos(r, top = r.bottom - side / 2f, rows = 1, side = side / 2f, blue = blue) }
        var y = r.top + rows.toFloat() * side + 9f
        t.producer?.let { producer ->
            pen.write(producer, Face.COCHIN_ITALIC, 3.6f, ink, x = cx, y = y, maxWidth = r.width() - 12f)
        }
        val (lines, size) = pen.wrap(t.name, Face.COCHIN_BOLD, from = 9f, to = 5f, width = r.width() - 12f, lines = 2)
        y += 3f + size
        for (line in lines) {
            pen.write(line, Face.COCHIN_BOLD, size, ink, x = cx, y = y, maxWidth = r.width() - 12f)
            y += size * 1.05f
        }
        pen.diamond(cx, y + 0.5f, 1f, blue)
        t.appellation?.let { appellation ->
            pen.write(appellation.uppercase(), Face.COPPERPLATE_BOLD, 2.7f, accent, tracking = 0.8f, x = cx, y = y + 7f, maxWidth = r.width() - 12f)
        }
        t.classification?.let { classification ->
            pen.write(classification, Face.BASKERVILLE_ITALIC, 2.6f, ink.opacity(0.8f), x = cx, y = y + 12f, maxWidth = r.width() - 12f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.COCHIN_BOLD, 6.5f, ink, x = cx, y = r.bottom - (if (v.framed) side / 2f + 5f else 9f))
        }
    }

    // Germany and Austria: the grapes of the estate, Gill Sans, the Prädikat in a
    // box; red, white, red across the top for an Austrian look.
    private fun germany(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        if (v.framed) { pen.stroke(path(r.inset(2f)), accent.opacity(0.8f), 0.35f) }
        if (v.banded) {
            pen.fill(path(box(x = r.left, y = r.top, width = r.width(), height = 3f)), Ink.of(v.mark))
            pen.fill(path(box(x = r.left, y = r.top + 6f, width = r.width(), height = 3f)), Ink.of(v.mark))
        }
        val top = r.top + (if (v.banded) 11f else 4f)
        when (v.emblem) {
        Emblem.GRAPES -> { pen.grapes(cx = cx, y = top, ink = accent, scale = 0.75f) }
        Emblem.CREST -> { pen.crest(cx = cx, y = top, ink = accent, scale = 0.6f) }
        else -> Unit
        }
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.GILL_SANS, 2.4f, ink, tracking = 0.6f, x = cx, y = top + 16f, maxWidth = r.width() - 6f)
        }
        pen.fill(path(box(x = cx - 8f, y = top + 18.5f, width = 16f, height = 0.3f)), accent)
        val (lines, size) = pen.wrap(t.name, Face.GILL_SANS, from = 6.2f, to = 3.6f, width = r.width() - 6f, lines = 3)
        var y = top + 21f + size
        for (line in lines) {
            pen.write(line, Face.GILL_SANS, size, ink, x = cx, y = y, maxWidth = r.width() - 6f)
            y += size * 1.1f
        }
        t.classification?.let { classification ->
            val label = classification.uppercase()
            val width = min(pen.measure(label, Face.GILL_SANS, 2.3f, tracking = 0.4f), r.width() - 10f)
            pen.stroke(path(box(x = cx - width / 2f - 1.8f, y = y - 1f, width = width + 3.6f, height = 4.8f)), accent, 0.35f)
            pen.write(label, Face.GILL_SANS, 2.3f, accent, tracking = 0.4f, x = cx, y = y + 2.6f, maxWidth = r.width() - 10f)
            y += 6f
        }
        t.appellation?.takeIf { !t.name.holds(it) }?.let { appellation ->
            pen.write(appellation.uppercase(), Face.SYSTEM_REGULAR, 1.9f, ink.opacity(0.75f), tracking = 0.3f, x = cx, y = y + 2.5f, maxWidth = r.width() - 6f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.GILL_SANS, 5.4f, ink, x = cx, y = r.bottom - 6f)
        }
    }

    // The New World: white space, a line drawing of the land, the name in Avenir.
    private fun newWorld(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        val mark = Ink.of(v.mark)
        val x0 = r.left + 8f
        val x1 = r.right - 8f
        val base = r.top + 44f
        pen.paper(r, v)
        when (v.emblem) {
        Emblem.MOUNTAINS -> {
            pen.fill(path { p ->
                p.addLines(PointF(x0, base), PointF(x0 + 8f, base - 11f), PointF(cx - 6f, base - 6f), PointF(cx + 12f, base - 20f), PointF(x1, base))
                p.close()
            }, mark.opacity(0.35f))
            pen.stroke(path { p ->
                p.addLines(PointF(x0, base), PointF(x0 + 12f, base - 18f), PointF(x0 + 19f, base - 10f), PointF(cx + 2f, base - 28f), PointF(x1 - 10f, base - 12f), PointF(x1 - 5f, base - 17f), PointF(x1, base - 8f))
            }, ink, 0.6f)
        }
        Emblem.SUN -> {
            pen.fill(oval(box(x = cx - 11f, y = base - 24f, width = 22f, height = 22f)), mark)
            for (i in 0 until 4) {
                val stripe = box(x = cx - 13f, y = base - 11f + i * 2.6f, width = 26f, height = 0.9f + i * 0.25f)
                pen.fill(path(stripe), Ink.of(v.paper))
            }
        }
        else -> {
            for ((dx, dy, size) in listOf(Triple(0.0f, -30.0f, 3.4f), Triple(-10f, -16f, 2.8f), Triple(10f, -20f, 3f), Triple(1f, -5f, 3.2f), Triple(5f, -12f, 1.4f))) {
                pen.star(cx + dx, base + dy, size, mark)
            }
        }
        }
        pen.fill(path(box(x = x0, y = base + 1f, width = x1 - x0, height = 0.5f)), ink)
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.AVENIR_HEAVY, 4.2f, ink, tracking = 1.2f, x = cx, y = r.top + 58f, maxWidth = r.width() - 12f)
        }
        val (lines, size) = pen.wrap(t.name, Face.AVENIR_MEDIUM, from = 5.4f, to = 3.6f, width = r.width() - 12f, lines = 2)
        lines.forEachIndexed { i, line ->
            pen.write(line, Face.AVENIR_MEDIUM, size, ink, x = cx, y = r.top + 66f + i * size * 1.15f, maxWidth = r.width() - 12f)
        }
        t.appellation?.let { appellation ->
            pen.write(appellation.uppercase(), Face.AVENIR_MEDIUM, 2.2f, ink.opacity(0.8f), tracking = 1f, x = cx, y = r.bottom - 17f, maxWidth = r.width() - 12f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.AVENIR_HEAVY, 4f, accent, tracking = 0.6f, x = cx, y = r.bottom - 9f)
        }
    }

    // Sparkling wines beyond Champagne: Futura capitals and a sash across the label.
    private fun sparkling(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val sash = Ink.of(v.mark)
        val paper = Ink.of(v.paper)
        val shape = rounded(r, cornerRadius = 3f)
        pen.paper(shape, bounds = r, v)
        val tilt = if (v.banded) 0f else Math.toDegrees(atan2(-34.0, r.width().toDouble())).toFloat()
        var clipped = pen
        clipped = clipped.clip(shape)
        clipped = clipped.translate(x = cx, y = r.top + 59f)
        clipped = clipped.rotate(tilt)
        clipped.fill(path(box(x = -r.width(), y = -6f, width = r.width() * 2f, height = 12f)), sash)
        if (v.framed) { pen.stroke(rounded(r.inset(3f), cornerRadius = 2f), ink.opacity(0.6f), 0.3f) }
        t.producer?.let { producer ->
            pen.write(producer.uppercase(), Face.FUTURA_MEDIUM, 2.6f, ink, tracking = 1f, x = cx, y = r.top + 12f, maxWidth = r.width() - 14f)
        }
        val (lines, size) = pen.wrap(t.name.uppercase(), Face.FUTURA_BOLD, from = 7f, to = 4f, width = r.width() - 14f, lines = 2)
        lines.forEachIndexed { i, line ->
            pen.write(line, Face.FUTURA_BOLD, size, ink, tracking = 0.3f, x = cx, y = r.top + 20f + size + i * size * 1.05f, maxWidth = r.width() - 14f)
        }
        t.appellation?.let { appellation ->
            pen.translate(cx, r.top + 59f).rotate(tilt).write(appellation.uppercase(), Face.FUTURA_BOLD, 3f, paper, tracking = 1f, x = 0f, y = 1.1f, maxWidth = r.width() - 16f)
        }
        t.classification?.let { classification ->
            pen.write(classification.uppercase(), Face.FUTURA_MEDIUM, 2.3f, ink, tracking = 0.6f, x = r.left + 7f, y = r.bottom - 7f, align = Align.LEADING, maxWidth = r.width() / 2f - 8f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.FUTURA_BOLD, 5f, ink, x = r.right - 7f, y = r.bottom - 7f, align = Align.TRAILING)
        }
    }
}
