package com.polyforms.vinarium.shared.bottle

import android.graphics.PointF
import android.graphics.RectF
import kotlin.math.atan2

/**
 * The labels of the home vignettes, where the bottle is cropped to its label (`BottleLabelLegible.swift`):
 * the same paper, ornaments, faces and colours as `FineLabels`, the text set large enough to read.
 */
internal object LegibleLabels {
    /** Draws the label of `look` in `rect`, laid flat. */
    fun draw(look: LabelLook, text: LabelText, rect: RectF, pen: LabelPen) {
        // A Burgundy is titled by its appellation: it makes its own way through the name.
        val words = if (look.family == LabelFamily.BURGUNDY) text else text.shortened
        when (look.family) {
            LabelFamily.CHATEAU -> legibleChateau(look, words, rect, pen)
            LabelFamily.BURGUNDY -> legibleBurgundy(look, words, rect, pen)
            LabelFamily.CHAMPAGNE -> legibleChampagne(look, words, rect, pen)
            LabelFamily.PROVENCE -> legibleProvence(look, words, rect, pen)
            LabelFamily.SOUTH -> legibleSouth(look, words, rect, pen)
            LabelFamily.ALSACE -> legibleAlsace(look, words, rect, pen)
            LabelFamily.SWEET -> legibleSweet(look, words, rect, pen)
            LabelFamily.NATURAL -> legibleNatural(look, words, rect, pen)
            LabelFamily.ITALY -> legibleItaly(look, words, rect, pen)
            LabelFamily.SPIRIT -> legibleSpirit(look, words, rect, pen)
            LabelFamily.LOIRE -> legibleLoire(look, words, rect, pen)
            LabelFamily.RHONE -> legibleRhone(look, words, rect, pen)
            LabelFamily.SPAIN -> legibleSpain(look, words, rect, pen)
            LabelFamily.PORTUGAL -> legiblePortugal(look, words, rect, pen)
            LabelFamily.GERMANY -> legibleGermany(look, words, rect, pen)
            LabelFamily.NEW_WORLD -> legibleNewWorld(look, words, rect, pen)
            LabelFamily.SPARKLING -> legibleSparkling(look, words, rect, pen)
        }
    }

    private fun legibleChateau(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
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
        Emblem.CASTLE -> { pen.castle(cx = cx, y = r.top + 10f, ink = ink, paper = Ink.of(v.paper)) }
        Emblem.CREST -> { pen.crest(cx = cx, y = r.top + 9f, ink = ink, scale = 1.1f) }
        else -> Unit
        }
        val (kicker, title) = t.chateauTitle
        val width = r.width() - 12f
        val blocks = listOf(
            kicker?.let { LabelBlock.text(pen.wrapBreaking(it.uppercase(), Face.COPPERPLATE_BOLD, from = 5.4f, to = 4.2f, width = width - 2f, lines = 2), Face.COPPERPLATE_BOLD, ink, tracking = 0.5f, leading = 1.18f) },
            LabelBlock.text(pen.wrapBreaking(title, Face.DIDOT_BOLD, from = 13f, to = 6.5f, width = width, lines = 3), Face.DIDOT_BOLD, ink, leading = 1f, gap = 4f),
            t.classification?.let { LabelBlock.line(it, Face.BASKERVILLE_ITALIC, 4.4f, accent, gap = 3.6f) },
            LabelBlock.rule(width = 18f, height = 0.5f, color = accent, gap = 2.8f),
            t.appellation?.let { LabelBlock.line(it.uppercase(), Face.COPPERPLATE_BOLD, 4f, ink, tracking = 0.4f, gap = 3.4f) },
        )
        pen.stack(blocks, x = cx, top = r.top + (if (v.emblem == Emblem.NONE) 9f else 28.5f), bottom = r.bottom - (if (v.banded) 30f else 23f), maxWidth = width)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 8f, ink, x = cx, y = r.bottom - (if (v.banded) 20f else 12.5f))
        }
    }

    private fun legibleBurgundy(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        // The producer takes two lines when it needs them, and the band or the rule
        // under it moves down with it.
        val producer = t.producer?.let { pen.wrapBreaking(it.uppercase(), Face.SYSTEM_SEMIBOLD, from = 5.4f, to = 4.2f, width = r.width() - 12f, lines = 2) }
        val head = if ((producer?.first?.size ?: 0) > 1) 21f else 15f
        if (v.banded) {
            pen.fill(path(box(x = r.left, y = r.top, width = r.width(), height = head)), accent)
        } else {
            pen.fill(path(box(x = r.left + 8f, y = r.top + head, width = r.width() - 16f, height = 0.4f)), ink.opacity(0.6f))
        }
        producer?.let { producer ->
            pen.stack(
                listOf(LabelBlock.text(producer, Face.SYSTEM_SEMIBOLD, if (v.banded) Ink.of(v.paper) else ink, tracking = 0.35f, leading = 1.2f)),
                x = cx, top = r.top + (if (v.banded) 1.5f else 3f), bottom = r.top + head - 1.5f, maxWidth = r.width() - 8f
            )
        }
        var title = t.name
        var climat = t.appellation?.let { if (t.name.holds(it)) null else it }
        t.appellation?.takeIf { t.name.startsWith(it, ignoreCase = true) }?.let { appellation ->
            val rest = t.name.drop(appellation.length).trim()
            title = appellation
            climat = rest.ifEmpty { null }
        }
        val blocks = listOf(
            LabelBlock.text(pen.wrapBreaking(title, Face.BASKERVILLE_BOLD, from = 11.5f, to = 6.5f, width = r.width() - 8f, lines = 3), Face.BASKERVILLE_BOLD, ink, leading = 1.08f),
            climat?.let { LabelBlock.text(pen.wrapBreaking(it, Face.BASKERVILLE_ITALIC, from = 6.4f, to = 5f, width = r.width() - 10f, lines = 2), Face.BASKERVILLE_ITALIC, accent, leading = 1.12f, gap = 3.8f) },
        )
        pen.stack(blocks, x = cx, top = r.top + head + 3f, bottom = r.bottom - 24f, maxWidth = r.width() - 8f)
        pen.fill(path(box(x = r.left + 8f, y = r.bottom - 21f, width = r.width() - 16f, height = 0.4f)), ink.opacity(0.6f))
        val crest = v.emblem == Emblem.CREST
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.BASKERVILLE_BOLD, if (crest) 6.2f else 7.4f, ink, x = r.left + 7f, y = r.bottom - 9.5f, align = Align.LEADING)
        }
        t.classification?.let { classification ->
            pen.write(classification.uppercase(), Face.SYSTEM_SEMIBOLD, if (crest) 3.6f else 4.4f, accent, tracking = 0.3f, x = r.right - 7f, y = r.bottom - 10f, align = Align.TRAILING, maxWidth = r.width() / 2f - (if (crest) 15f else 4f))
        }
        if (crest) { pen.crest(cx = cx, y = r.bottom - 17f, ink = accent, scale = 0.7f) }
    }

    private fun legibleChampagne(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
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
        t.appellation?.let { appellation ->
            pen.write(appellation.uppercase(), Face.COPPERPLATE_BOLD, 3.6f, ink, tracking = 0.7f, x = cx, y = r.top + 15.5f, maxWidth = r.width() - 24f)
        }
        val crest = v.emblem == Emblem.CREST
        if (crest) {
            pen.crest(cx = cx, y = r.top + 18f, ink = ink, scale = 0.45f)
        } else {
            pen.diamond(cx, r.top + 20.5f, 1.2f, ink)
        }
        // The house's name, on its band when the look has one, clipped to the shield.
        var inside = pen
        inside = inside.clip(shield)
        val (kicker, title) = t.producer?.let { it to t.name } ?: (t.name to null)
        val blocks = listOf(
            LabelBlock.text(
                pen.wrapBreaking(kicker.uppercase(), Face.COPPERPLATE_BOLD, from = 6.4f, to = 4.6f, width = r.width() - 24f, lines = 2), Face.COPPERPLATE_BOLD,
                if (v.banded) Ink.of(v.paper) else ink, tracking = 0.3f, leading = 1.15f,
                band = if (v.banded) Band(color = ink, x = r.left, width = r.width(), pad = 2f) else null
            ),
            title?.let { LabelBlock.text(pen.wrapBreaking(it, Face.DIDOT_ITALIC, from = 9.5f, to = 6f, width = r.width() - 22f, lines = 2), Face.DIDOT_ITALIC, ink, leading = 1.08f, gap = if (v.banded) 5f else 4f) },
            t.classification?.let { LabelBlock.line(it, Face.BASKERVILLE_ITALIC, 4.2f, ink.opacity(0.85f), gap = 3.2f) },
        )
        inside.stack(blocks, x = cx, top = r.top + (if (crest) 28f else 25f), bottom = r.bottom - 26f, maxWidth = r.width() - 22f)
        pen.stroke(shield, ink, 0.8f)
        val inner = shield.scaled(0.9f, cx, r.centerY())
        pen.stroke(inner, ink, 0.3f)
    }

    private fun legibleProvence(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        pen.fill(path(r), Ink.of(v.paper).opacity(0.82f))
        if (v.framed) { pen.stroke(path(r.inset(2f)), ink.opacity(0.5f), 0.3f) }
        if (v.banded) {
            for (i in 0 until 3) {
                pen.fill(path(box(x = r.left + 6f, y = r.top + 6f + i * 3.6f, width = r.width() - 12f, height = 2f)), Ink.of(v.mark))
            }
        } else {
            pen.fill(oval(box(x = cx - 6f, y = r.top + 5f, width = 12f, height = 12f)), Ink.of(v.mark))
        }
        pen.fill(path(box(x = r.left + 4f, y = r.top + 19.5f, width = r.width() - 8f, height = 0.4f)), ink.opacity(0.5f))
        val width = r.width() - 8f
        val appellation = t.appellation?.let { if (t.name.holds(it)) null else it }
        val blocks = listOf(
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it.uppercase(), Face.FUTURA_MEDIUM, from = 4.8f, to = 3.8f, width = width - 4f, lines = 2), Face.FUTURA_MEDIUM, ink, tracking = 0.4f, leading = 1.18f) },
            LabelBlock.text(pen.wrapBreaking(t.name, Face.FUTURA_MEDIUM, from = 11f, to = 6f, width = width, lines = 2), Face.FUTURA_MEDIUM, ink, tracking = 0.1f, leading = 1.02f, gap = 3.6f),
            appellation?.let { LabelBlock.line(it, Face.SNELL_ROUNDHAND, 6.6f, ink, gap = 3f) },
        )
        pen.stack(blocks, x = cx, top = r.top + 22.5f, bottom = r.bottom - 12.5f, maxWidth = width)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.FUTURA_MEDIUM, 5.2f, ink, tracking = 0.5f, x = cx, y = r.bottom - 5.5f)
        }
    }

    private fun legibleSouth(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val stamp = Ink.of(v.mark)
        pen.paper(r, v)
        for (i in 0 until 14) {
            pen.fill(path(box(x = r.left, y = r.top + 4f + i * 7f, width = r.width(), height = 0.25f)), ink.opacity(0.06f))
        }
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.top, width = 4f, height = r.height())), stamp) }
        t.producer?.let { producer ->
            pen.stack(
                listOf(LabelBlock.text(pen.wrapBreaking(producer, Face.BASKERVILLE_ITALIC, from = 6f, to = 4.6f, width = r.width() - 10f, lines = 2), Face.BASKERVILLE_ITALIC, ink, leading = 1.05f)),
                x = cx, top = r.top + 4f, bottom = r.top + 15f, maxWidth = r.width() - 10f
            )
        }
        if (v.emblem == Emblem.CREST) {
            pen.crest(cx = cx, y = r.top + 16f, ink = ink, scale = 0.45f)
        } else {
            pen.diamond(cx - 10f, r.top + 19f, 0.9f, ink)
            pen.diamond(cx, r.top + 19f, 1.2f, ink)
            pen.diamond(cx + 10f, r.top + 19f, 0.9f, ink)
        }
        val appellation = t.appellation?.let { if (t.name.holds(it)) null else it }
        val blocks = listOf(
            LabelBlock.text(pen.wrapBreaking(t.name.uppercase(), Face.COPPERPLATE_BOLD, from = 11f, to = 6.5f, width = r.width() - 10f, lines = 3), Face.COPPERPLATE_BOLD, ink, tracking = 0.15f, leading = 1.05f),
            appellation?.let { LabelBlock.line(it.uppercase(), Face.SYSTEM_SEMIBOLD, 4f, ink.opacity(0.75f), tracking = 0.3f, gap = 3.4f) },
        )
        pen.stack(blocks, x = cx, top = r.top + 25f, bottom = r.bottom - 32f, maxWidth = r.width() - 10f)
        val center = PointF(cx + 14f, r.bottom - 20f)
        pen.stroke(oval(box(x = center.x - 10f, y = center.y - 10f, width = 20f, height = 20f)), stamp, 0.9f)
        pen.stroke(oval(box(x = center.x - 8.2f, y = center.y - 8.2f, width = 16.4f, height = 16.4f)), stamp, 0.35f)
        val vintage = t.vintage
        if (vintage != null) {
            pen.write(vintage.toString(), Face.COPPERPLATE_BOLD, 6f, stamp, x = center.x, y = center.y + 2.4f, maxWidth = 15f)
        } else {
            pen.diamond(center.x, center.y, 1.6f, stamp)
        }
        t.classification?.let { classification ->
            pen.write(classification, Face.BASKERVILLE_ITALIC, 4f, ink.opacity(0.8f), x = r.left + 7f, y = r.bottom - 14.5f, align = Align.LEADING, maxWidth = 28f)
        }
    }

    private fun legibleAlsace(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val band = Ink.of(v.mark)
        pen.paper(r, v)
        val producer = t.producer?.let { pen.wrapBreaking(it.uppercase(), Face.SYSTEM_BOLD, from = 3.8f, to = 3.2f, width = r.width() - 6f, lines = 2) }
        val head = if ((producer?.first?.size ?: 0) > 1) 16f else 11f
        pen.fill(path(box(x = r.left, y = r.top, width = r.width(), height = head)), band)
        producer?.let { producer ->
            pen.stack(
                listOf(LabelBlock.text(producer, Face.SYSTEM_BOLD, Ink.WHITE, tracking = 0.25f, leading = 1.2f)),
                x = cx, top = r.top + 1.5f, bottom = r.top + head - 1.5f, maxWidth = r.width() - 4f
            )
        }
        val crest = v.emblem == Emblem.CREST
        if (crest) { pen.crest(cx = cx, y = r.top + head + 2f, ink = band, scale = 0.5f) }
        val blocks = listOf(
            t.appellation?.let { LabelBlock.line(it.uppercase(), Face.COPPERPLATE_BOLD, 3.3f, band, tracking = 0.6f) },
            LabelBlock.text(pen.wrapBreaking(t.name, Face.DIDOT_BOLD_ITALIC, from = 8.6f, to = 5.2f, width = r.width() - 4f, lines = 3), Face.DIDOT_BOLD_ITALIC, ink, leading = 1.08f, gap = 4f),
            t.classification?.let { LabelBlock.line(it.uppercase(), Face.SYSTEM_BOLD, 3.2f, band, tracking = 0.5f, gap = 3.8f) },
        )
        pen.stack(blocks, x = cx, top = r.top + head + (if (crest) 12f else 3f), bottom = r.bottom - (if (v.banded) 15.5f else 20f), maxWidth = r.width() - 4f)
        if (v.banded) {
            pen.fill(path(box(x = r.left, y = r.bottom - 13f, width = r.width(), height = 13f)), band)
            t.vintage?.let { vintage ->
                pen.write(vintage.toString(), Face.DIDOT_BOLD, 5.6f, Ink.WHITE, x = cx, y = r.bottom - 4.4f)
            }
        } else {
            pen.fill(path(box(x = cx - 6f, y = r.bottom - 17.5f, width = 12f, height = 0.4f)), band)
            t.vintage?.let { vintage ->
                pen.write(vintage.toString(), Face.DIDOT_BOLD, 5.6f, ink, x = cx, y = r.bottom - 7.5f)
            }
        }
    }

    private fun legibleSweet(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        pen.stroke(rounded(r.inset(3f), cornerRadius = 3f), accent, 0.6f)
        for (corner in listOf(PointF(r.left + 3f, r.top + 3f), PointF(r.right - 3f, r.top + 3f), PointF(r.left + 3f, r.bottom - 3f), PointF(r.right - 3f, r.bottom - 3f))) {
            pen.fill(oval(box(x = corner.x - 1.6f, y = corner.y - 1.6f, width = 3.2f, height = 3.2f)), accent)
        }
        val crest = v.emblem == Emblem.CREST
        if (crest) { pen.crest(cx = cx, y = r.top + 7f, ink = accent, scale = 0.6f) }
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.bottom - 21f, width = r.width(), height = 11f)), accent) }
        val (kicker, title) = t.chateauTitle
        val blocks = listOf(
            kicker?.let { LabelBlock.text(pen.wrapBreaking(it.uppercase(), Face.COPPERPLATE_BOLD, from = 5f, to = 4f, width = r.width() - 12f, lines = 2), Face.COPPERPLATE_BOLD, ink, tracking = 0.5f, leading = 1.18f) },
            LabelBlock.text(pen.wrapBreaking(title, Face.SNELL_ROUNDHAND, from = 15f, to = 9f, width = r.width() - 10f, lines = 2), Face.SNELL_ROUNDHAND, ink, leading = 0.95f, gap = 3f),
            LabelBlock.rule(width = 20f, height = 0.5f, color = accent, gap = 3.4f),
            t.appellation?.let { LabelBlock.line(it.uppercase(), Face.COPPERPLATE_BOLD, 4.4f, accent, tracking = 0.5f, gap = 3.6f) },
            t.classification?.let { LabelBlock.line(it, Face.BASKERVILLE_ITALIC, 4.2f, ink.opacity(0.8f), gap = 3f) },
        )
        pen.stack(blocks, x = cx, top = r.top + (if (crest) 18f else 8f), bottom = r.bottom - 24f, maxWidth = r.width() - 12f)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 8f, if (v.banded) Ink.of(v.paper) else ink, x = cx, y = r.bottom - 12.5f)
        }
    }

    private fun legibleNatural(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val ink = Ink.of(v.ink)
        pen.paper(r, v)
        var inside = pen
        inside = inside.clip(path(r))
        if (v.banded) {
            for (i in 0 until 3) {
                inside.fill(path(box(x = r.right - 17f + i * 5f, y = r.top, width = 3f, height = 46f)), Ink.of(v.mark))
            }
        } else {
            inside.fill(oval(box(x = r.right - 28f, y = r.top + 6f, width = 40f, height = 40f)), Ink.of(v.mark))
        }
        t.producer?.let { producer ->
            pen.write(producer.lowercase(), Face.FUTURA_MEDIUM, 5f, ink, x = r.left + 7f, y = r.top + 12f, align = Align.LEADING, maxWidth = r.width() - 30f)
        }
        pen.stack(
            listOf(LabelBlock.text(pen.wrapBreaking(t.name, Face.FUTURA_HEAVY, from = 15f, to = 8f, width = r.width() - 12f, lines = 3), Face.FUTURA_HEAVY, ink, tracking = -0.4f, leading = 0.95f)),
            x = r.left + 6f, top = r.top + 17f, bottom = r.bottom - 17f, maxWidth = r.width() - 12f, align = Align.LEADING
        )
        t.appellation?.let { appellation ->
            pen.write(appellation.lowercase(), Face.FUTURA_MEDIUM, 4.2f, ink, tracking = 0.2f, x = r.left + 7f, y = r.bottom - 8f, align = Align.LEADING, maxWidth = r.width() - 30f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.FUTURA_BOLD, 5.4f, ink, x = r.right - 7f, y = r.bottom - 8f, align = Align.TRAILING)
        }
    }

    private fun legibleItaly(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        pen.paper(r, v)
        if (v.emblem == Emblem.CASTLE) {
            pen.castle(cx = cx, y = r.top + 7f, ink = accent, paper = Ink.of(v.paper))
        } else {
            pen.crest(cx = cx, y = r.top + 8f, ink = accent, scale = 1.1f)
        }
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.bottom - 18f, width = r.width(), height = 11f)), accent) }
        val mention = t.appellation?.let { if (t.name.holds(it)) null else it } ?: t.classification
        val blocks = listOf(
            LabelBlock.text(pen.wrapBreaking(t.name.uppercase(), Face.DIDOT_BOLD, from = 10.5f, to = 6f, width = r.width() - 9f, lines = 3), Face.DIDOT_BOLD, ink, tracking = 0.3f, leading = 1.08f),
            mention?.let { LabelBlock.line(it.uppercase(), Face.SYSTEM_SEMIBOLD, 3.9f, ink.opacity(0.8f), tracking = 0.3f, gap = 3.4f) },
            LabelBlock.rule(width = 24f, height = 0.4f, color = accent, gap = 2.8f),
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it, Face.BASKERVILLE_ITALIC, from = 6f, to = 4.6f, width = r.width() - 10f, lines = 2), Face.BASKERVILLE_ITALIC, ink, leading = 1.12f, gap = 3.8f) },
        )
        pen.stack(blocks, x = cx, top = r.top + 27f, bottom = r.bottom - 21f, maxWidth = r.width() - 8f)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 7f, if (v.banded) Ink.of(v.paper) else accent, x = cx, y = r.bottom - 10f)
        }
    }

    private fun legibleSpirit(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        pen.paper(r, v)
        if (v.framed) { pen.stroke(path(r.inset(4f)), ink, 0.5f) }
        if (v.banded) { pen.fill(path(box(x = r.left, y = r.top + 11.5f, width = r.width(), height = 9f)), ink) }
        if (v.emblem == Emblem.CREST) { pen.crest(cx = cx, y = r.top + 4f, ink = ink, scale = 0.5f) }
        t.kind?.let { kind ->
            pen.write(kind.uppercase(), Face.COPPERPLATE_BOLD, 4.4f, if (v.banded) Ink.of(v.paper) else ink, tracking = 0.8f, x = cx, y = r.top + 18.2f, maxWidth = r.width() - 14f)
        }
        pen.fill(path(box(x = cx - 14f, y = r.top + 22.5f, width = 28f, height = 0.4f)), ink)
        val (title, subtitle) = t.producer?.let { it to t.name } ?: (t.name to null)
        val blocks = listOf(
            LabelBlock.text(pen.wrapBreaking(title.uppercase(), Face.DIDOT_BOLD, from = 11f, to = 6.5f, width = r.width() - 14f, lines = 2), Face.DIDOT_BOLD, ink, tracking = 0.3f, leading = 1.08f),
            subtitle?.let { LabelBlock.text(pen.wrapBreaking(it, Face.BASKERVILLE_ITALIC, from = 5.4f, to = 4.2f, width = r.width() - 14f, lines = 2), Face.BASKERVILLE_ITALIC, ink, leading = 1.15f, gap = 3f) },
        )
        pen.stack(blocks, x = cx, top = r.top + 27f, bottom = r.top + 80f, maxWidth = r.width() - 14f)
        val center = PointF(cx, r.top + 94f)
        pen.stroke(oval(box(x = center.x - 11f, y = center.y - 11f, width = 22f, height = 22f)), ink, 0.6f)
        val vintage = t.vintage
        if (vintage != null) {
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 6.4f, ink, x = center.x, y = center.y + 2.3f, maxWidth = 19f)
        } else {
            pen.diamond(center.x, center.y, 2f, ink)
        }
    }

    private fun legibleLoire(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        val river = Ink.of(v.mark)
        val left = r.left + 7f
        pen.paper(r, v)
        val crest = v.emblem == Emblem.CREST
        if (crest) { pen.crest(cx = left + 3f, y = r.top + 6f, ink = ink, scale = 0.55f) }
        val textLeft = if (crest) left + 9f else left
        val producer = t.producer?.let { pen.wrapBreaking(it.uppercase(), Face.OPTIMA, from = 5f, to = 4f, width = r.right - 7f - textLeft, lines = 2) }
        val head = if ((producer?.first?.size ?: 0) > 1) 19f else 14f
        producer?.let { producer ->
            pen.stack(
                listOf(LabelBlock.text(producer, Face.OPTIMA, ink, tracking = 0.5f, leading = 1.18f)),
                x = textLeft, top = r.top + 5f, bottom = r.top + head - 1f, maxWidth = r.right - 7f - textLeft, align = Align.LEADING
            )
        }
        if (v.framed) { pen.fill(path(box(x = left, y = r.top + head + 1.5f, width = r.width() - 14f, height = 0.35f)), ink.opacity(0.5f)) }
        val appellation = t.appellation?.let { if (t.name.holds(it)) null else it }
        val blocks = listOf(
            LabelBlock.text(pen.wrapBreaking(t.name, Face.OPTIMA, from = 12f, to = 6.5f, width = r.width() - 14f, lines = 3), Face.OPTIMA, ink, leading = 1.06f),
            appellation?.let { LabelBlock.line(it, Face.BASKERVILLE_ITALIC, 5f, accent, gap = 3f) },
            t.classification?.let { LabelBlock.line(it.uppercase(), Face.OPTIMA, 4f, accent, tracking = 0.4f, gap = 3f) },
        )
        pen.stack(blocks, x = left, top = r.top + head + 5f, bottom = r.bottom - 29f, maxWidth = r.width() - 14f, align = Align.LEADING)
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
            pen.write(vintage.toString(), Face.OPTIMA_BOLD, 6.4f, ink, x = r.right - 7f, y = r.bottom - 6.5f, align = Align.TRAILING)
        }
    }

    private fun legibleRhone(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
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
            pen.crest(cx = cx, y = r.top + 8f, ink = accent, scale = 1f)
        } else {
            pen.keys(cx = cx, y = r.top + 21f, ink = accent, scale = 0.85f)
        }
        val width = r.width() - 9f
        val appellation = t.appellation?.let { if (t.name.holds(it)) null else it }
        val blocks = listOf(
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it, Face.COCHIN_ITALIC, from = 6f, to = 4.6f, width = width - 4f, lines = 2), Face.COCHIN_ITALIC, ink, leading = 1.05f) },
            LabelBlock.text(pen.wrapBreaking(t.name.uppercase(), Face.COCHIN_BOLD, from = 11f, to = 6f, width = width, lines = 2), Face.COCHIN_BOLD, ink, tracking = 0.15f, leading = 1.05f, gap = 3.4f),
            appellation?.let {
                LabelBlock.line(
                    it.uppercase(), Face.COPPERPLATE_BOLD, 4f, if (v.banded) Ink.of(v.paper) else accent, tracking = 0.6f, gap = if (v.banded) 5f else 3.6f,
                    maxWidth = width - 4f, band = if (v.banded) Band(color = accent, x = r.left, width = r.width(), pad = 1.8f) else null
                )
            },
            t.classification?.let { LabelBlock.line(it, Face.BASKERVILLE_ITALIC, 4.2f, ink.opacity(0.8f), gap = if (v.banded && appellation != null) 4.6f else 3f) },
        )
        pen.stack(blocks, x = cx, top = r.top + 31f, bottom = r.bottom - 17.5f, maxWidth = width)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.COCHIN_BOLD, 7f, ink, x = cx, y = r.bottom - 8.5f)
            pen.fill(path(box(x = cx - 20f, y = r.bottom - 10.8f, width = 8f, height = 0.35f)), accent)
            pen.fill(path(box(x = cx + 12f, y = r.bottom - 10.8f, width = 8f, height = 0.35f)), accent)
        }
    }

    private fun legibleSpain(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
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
        val crest = v.emblem == Emblem.CREST
        if (crest) { pen.crest(cx = cx, y = r.top + 9f, ink = accent, scale = 0.9f) }
        val onBand = t.classification ?: t.appellation
        val blocks = listOf(
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it.uppercase(), Face.COPPERPLATE_BOLD, from = 5f, to = 4f, width = r.width() - 14f, lines = 2), Face.COPPERPLATE_BOLD, ink, tracking = 0.4f, leading = 1.18f) },
            LabelBlock.text(pen.wrapBreaking(t.name, Face.DIDOT_BOLD, from = 12f, to = 7f, width = r.width() - 12f, lines = 2), Face.DIDOT_BOLD, ink, leading = 1.05f, gap = 3.6f),
            onBand?.let {
                LabelBlock.line(it.uppercase(), Face.COPPERPLATE_BOLD, 4.4f, paper, tracking = 0.6f, gap = 5f, maxWidth = r.width() - 10f,
                    band = Band(color = accent, x = r.left, width = r.width(), pad = 2.2f))
            },
            if (t.classification != null) t.appellation?.let { LabelBlock.line(it, Face.BASKERVILLE_ITALIC, 4.6f, ink, gap = 5f) } else null,
        )
        pen.stack(blocks, x = cx, top = r.top + (if (crest) 25f else 8f), bottom = r.bottom - 22f, maxWidth = r.width() - 12f)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.DIDOT_BOLD, 8f, ink, x = cx, y = r.bottom - 11f)
        }
    }

    private fun legiblePortugal(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
        val cx = r.centerX()
        val ink = Ink.of(v.ink)
        val accent = Ink.of(v.accent)
        val blue = Ink.of(v.mark)
        pen.paper(r, v)
        val side = r.width() / 6f
        val rows = if (v.banded) 2 else 1
        pen.azulejos(r, top = r.top, rows = rows, side = side, blue = blue)
        if (v.framed) { pen.azulejos(r, top = r.bottom - side / 2f, rows = 1, side = side / 2f, blue = blue) }
        val blocks = listOf(
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it, Face.COCHIN_ITALIC, from = 6f, to = 4.6f, width = r.width() - 12f, lines = 2), Face.COCHIN_ITALIC, ink, leading = 1.05f) },
            LabelBlock.text(pen.wrapBreaking(t.name, Face.COCHIN_BOLD, from = 12f, to = 7f, width = r.width() - 12f, lines = 2), Face.COCHIN_BOLD, ink, leading = 1.05f, gap = 3f),
            LabelBlock.diamond(radius = 1.2f, color = blue, gap = 3f),
            t.appellation?.let { LabelBlock.line(it.uppercase(), Face.COPPERPLATE_BOLD, 4.2f, accent, tracking = 0.5f, gap = 3f) },
            t.classification?.let { LabelBlock.line(it, Face.BASKERVILLE_ITALIC, 4.2f, ink.opacity(0.8f), gap = 3f) },
        )
        pen.stack(blocks, x = cx, top = r.top + rows.toFloat() * side + 4f, bottom = r.bottom - (if (v.framed) side / 2f + 13f else 17f), maxWidth = r.width() - 12f)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.COCHIN_BOLD, 7.5f, ink, x = cx, y = r.bottom - (if (v.framed) side / 2f + 4.5f else 8f))
        }
    }

    private fun legibleGermany(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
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
        var emblem = 0f
        when (v.emblem) {
        Emblem.GRAPES -> { pen.grapes(cx = cx, y = top, ink = accent, scale = 0.75f); emblem = 12f }
        Emblem.CREST -> { pen.crest(cx = cx, y = top, ink = accent, scale = 0.6f); emblem = 10f }
        else -> Unit
        }
        val appellation = t.appellation?.let { if (t.name.holds(it)) null else it }
        val blocks = listOf(
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it.uppercase(), Face.GILL_SANS, from = 3.8f, to = 3.2f, width = r.width() - 6f, lines = 2), Face.GILL_SANS, ink, tracking = 0.3f, leading = 1.2f) },
            LabelBlock.rule(width = 16f, height = 0.3f, color = accent, gap = 2.4f),
            LabelBlock.text(pen.wrapBreaking(t.name, Face.GILL_SANS, from = 8.6f, to = 5f, width = r.width() - 5f, lines = 3), Face.GILL_SANS, ink, leading = 1.08f, gap = 3f),
            t.classification?.let { LabelBlock.line(it.uppercase(), Face.GILL_SANS, 3.2f, accent, tracking = 0.3f, gap = 4.2f, maxWidth = r.width() - 9f, boxed = accent) },
            appellation?.let { LabelBlock.line(it.uppercase(), Face.SYSTEM_SEMIBOLD, 3f, ink.opacity(0.75f), tracking = 0.2f, gap = 3.6f) },
        )
        pen.stack(blocks, x = cx, top = top + emblem + 1f, bottom = r.bottom - 12f, maxWidth = r.width() - 5f)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.GILL_SANS, 5.8f, ink, x = cx, y = r.bottom - 5.5f)
        }
    }

    private fun legibleNewWorld(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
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
        val blocks = listOf(
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it.uppercase(), Face.AVENIR_HEAVY, from = 5.6f, to = 4.4f, width = r.width() - 12f, lines = 2), Face.AVENIR_HEAVY, ink, tracking = 0.6f, leading = 1.15f) },
            LabelBlock.text(pen.wrapBreaking(t.name, Face.AVENIR_MEDIUM, from = 9f, to = 5.5f, width = r.width() - 12f, lines = 2), Face.AVENIR_MEDIUM, ink, leading = 1.1f, gap = 3f),
            t.appellation?.let { LabelBlock.line(it.uppercase(), Face.AVENIR_MEDIUM, 4f, ink.opacity(0.8f), tracking = 0.5f, gap = 3.4f) },
        )
        pen.stack(blocks, x = cx, top = base + 5f, bottom = r.bottom - 15f, maxWidth = r.width() - 12f)
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.AVENIR_HEAVY, 5.4f, accent, tracking = 0.4f, x = cx, y = r.bottom - 6.5f)
        }
    }

    private fun legibleSparkling(v: LabelLook, t: LabelText, r: RectF, pen: LabelPen) {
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
        val blocks = listOf(
            t.producer?.let { LabelBlock.text(pen.wrapBreaking(it.uppercase(), Face.FUTURA_MEDIUM, from = 4.8f, to = 4f, width = r.width() - 14f, lines = 2), Face.FUTURA_MEDIUM, ink, tracking = 0.5f, leading = 1.18f) },
            LabelBlock.text(pen.wrapBreaking(t.name.uppercase(), Face.FUTURA_BOLD, from = 10f, to = 6f, width = r.width() - 14f, lines = 2), Face.FUTURA_BOLD, ink, tracking = 0.2f, leading = 1.05f, gap = 3f),
        )
        pen.stack(blocks, x = cx, top = r.top + 6f, bottom = r.top + (if (v.banded) 51f else 38f), maxWidth = r.width() - 14f)
        t.appellation?.let { appellation ->
            var along = pen
            along = along.translate(x = cx, y = r.top + 59f)
            along = along.rotate(tilt)
            along.write(appellation.uppercase(), Face.FUTURA_BOLD, 4.2f, paper, tracking = 0.6f, x = 0f, y = 1.5f, maxWidth = r.width() - 16f)
        }
        t.classification?.let { classification ->
            pen.write(classification.uppercase(), Face.FUTURA_MEDIUM, 3.8f, ink, tracking = 0.4f, x = r.left + 7f, y = r.bottom - 7f, align = Align.LEADING, maxWidth = r.width() / 2f - 8f)
        }
        t.vintage?.let { vintage ->
            pen.write(vintage.toString(), Face.FUTURA_BOLD, 6.4f, ink, x = r.right - 7f, y = r.bottom - 6.5f, align = Align.TRAILING)
        }
    }
}
