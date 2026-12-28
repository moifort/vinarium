package com.polyforms.vinarium.shared.bottle

import android.graphics.Bitmap
import android.graphics.RectF
import android.util.LruCache
import kotlin.math.abs
import kotlin.math.asin
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Takes the picture of a bottle (`BottlePhotograph.swift`, number for number): colours the glass
 * and the drink through the lengths of `BottleGlassware`, closes the neck, then wraps the papers
 * round the body and lights them with the light measured there. The labels are drawn flat, so any
 * name fits; nothing here knows what they say.
 */
object BottlePhotograph {
    /** How much of red, green and blue light a millimetre stops. */
    data class Tint(val red: Float, val green: Float, val blue: Float) {
        operator fun get(index: Int) = when (index) { 0 -> red; 1 -> green; else -> blue }
    }

    /** Millimetres above the foot of the foil. */
    data class Band(val from: Float, val to: Float, val colour: Int)

    sealed interface Closure {
        /** Lengths in millimetres down the neck; `metal` from 0, a lacquer, to 1, a mirror. */
        data class Foil(val length: Float, val colour: Int, val metal: Float, val band: Band?) : Closure
        data class Wax(val length: Float, val colour: Int) : Closure
        data class Screw(val length: Float, val colour: Int) : Closure
        data class Crown(val colour: Int) : Closure
        data class Wood(val colour: Int) : Closure
        data class Cork(val colour: Int) : Closure
        data class Cage(val colour: Int) : Closure
        data class Swing(val colour: Int) : Closure
        data class Stopper(val colour: Int) : Closure
    }

    private data class Fitting(val name: String, val colour: Int, val over: Float)

    /** Its picture among the closures, its colour and how far it stands above the glass. */
    private val Closure.fitting: Fitting?
        get() = when (this) {
            is Closure.Foil, is Closure.Wax -> null
            is Closure.Screw -> Fitting("screw", colour, 1.6f)
            is Closure.Crown -> Fitting("crown", colour, 3.4f)
            is Closure.Wood -> Fitting("wood", colour, 16.6f)
            is Closure.Cork -> Fitting("cork", colour, 9.8f)
            is Closure.Cage -> Fitting("cage", colour, 20.6f)
            is Closure.Swing -> Fitting("swing", colour, 16.2f)
            is Closure.Stopper -> Fitting("stopper", colour, 34f)
        }

    /** A stopper goes down inside the neck, seen through the glass. */
    private val Closure.plug: Int?
        get() = if (this is Closure.Wood || this is Closure.Cork || this is Closure.Cage) 0xB08A5A else null

    /** Where the bottle stands in the drawing, in its units (300 to the height). */
    data class Place(
        val width: Float,
        val top: Float,
        val bottom: Float,
        val radius: Float,
        val neck: Float,
        val shoulderStart: Float,
        val shoulderEnd: Float,
    )

    sealed interface Subject

    data class Bottle(val model: String, val glass: Tint, val drink: Tint, val closure: Closure, val place: Place) : Subject

    /** A drink photographed whole beforehand, its paper blank: only the words are laid on it. */
    data class Ready(
        val file: String,
        /** The outline it was photographed from, whose sheet says how its paper is lit. */
        val model: String,
        val top: Float,
    ) : Subject {
        companion object {
            const val WIDTH = 160f
            const val BOTTOM = 296f
        }
    }

    enum class Matter {
        PAPER,

        /** Ink without a paper: no edge, no shade around it. */
        PRINT,
    }

    /** How a paper turns round the glass, in the units of the drawing; `reach` is the angle on each side. */
    data class Wrap(val radius: Float, val reach: Float) {
        /** The width of the paper laid flat. */
        val length: Float get() = 2 * radius * reach

        companion object {
            /** What looks `width` wide face on; `limit` keeps the edge off the rim of the glass. */
            fun facing(radius: Float, width: Float, limit: Float) = Wrap(radius, asin(min(limit, width / (2 * radius))))
        }
    }

    /** Something laid on the glass, drawn flat. */
    class Paper(
        val image: Bitmap,
        /** Where it shows, seen face on. */
        val rect: RectF,
        /** Null on the flat face of a square bottle. */
        val wrap: Wrap?,
        /** The colour of its gold ink, which shines like the leaf it stands for. */
        val gilt: Int? = null,
        val matter: Matter = Matter.PAPER,
    )

    /** How far the camera stood, in millimetres. */
    private const val DISTANCE = 1500f

    /** A bottle without its label, in the pixels of the drawing. */
    private class Blank(
        val light: List<BottlePlate>,
        val alpha: BottlePlate,
        /** How much of each pixel the glass covers, however clear it is. */
        val cover: BottlePlate,
        /** The light a white paper would send back, and a gilding. */
        val onPaper: BottlePlate,
        val onGilt: BottlePlate,
        /** Pixels in a millimetre. */
        val scale: Float,
        /** The height the camera stood at. */
        val eye: Float,
    ) {
        val bytes: Int get() = alpha.count * 7 * 4
    }

    /** The same glass serves many wines of a cellar. */
    private val blanks = object : LruCache<Pair<Subject, Float>, Blank>(48 * 1024 * 1024) {
        override fun sizeOf(key: Pair<Subject, Float>, value: Blank) = value.bytes
    }

    /** `density` is the number of pixels in a unit of the drawing. */
    private fun blank(subject: Subject, density: Float): Blank? {
        // Under a tenth of a pixel there is nothing left of a neck to work out.
        if (density < 0.1f) return null
        val key = subject to density
        blanks.get(key)?.let { return it }
        val made = when (subject) {
            is Bottle -> blankBottle(subject, density)
            is Ready -> blankReady(subject, density)
        } ?: return null
        blanks.put(key, made)
        return made
    }

    private fun blankBottle(bottle: Bottle, density: Float): Blank? {
        val ware = BottleGlassware.shipped ?: return null
        val model = ware.bottles[bottle.model] ?: return null
        val sheet = ware.sheet(bottle.model) ?: return null
        val place = bottle.place
        val (mouth, throat) = seat(bottle.closure, place, ware.closureNeck)
        val unit = (place.bottom - mouth) / model.height
        val fine = min(ware.density, unit * density * max(1f, place.radius / (model.radius * unit)))
        val (w, h) = model.size(fine / ware.density) ?: return null
        val plates = placed(coloured(bottle, ware, model, sheet, w, h), model, place, mouth, density)
        val light = plates.subList(0, 3).toMutableList()
        val neck = (place.shoulderStart - mouth) / model.shoulder[0]
        val alpha = close(bottle.closure, ware, throat * density, neck * density, mouth * density, light, plates[3])
        return Blank(
            light, alpha, cover = plates[6], onPaper = plates[4], onGilt = plates[5],
            scale = unit * density, eye = (mouth + (model.height - BottleGlassware.MARGIN) / 2 * unit) * density,
        )
    }

    /**
     * Where the mouth stands under its closure and the units in a millimetre of it. What stands on
     * the mouth takes its room from the neck and is cut to its width; on a neck too short for it,
     * it shrinks rather than reach the shoulder.
     */
    fun seat(closure: Closure, place: Place, neck: Float): Pair<Float, Float> {
        val over = closure.fitting?.over ?: 0f
        val throat = min(place.neck / neck, 0.65f * (place.shoulderStart - place.top) / max(over, 1f))
        return (place.top + over * throat) to throat
    }

    private fun blankReady(ready: Ready, density: Float): Blank? {
        val ware = BottleGlassware.shipped ?: return null
        val model = ware.bottles[ready.model] ?: return null
        val sheet = ware.sheet(ready.model) ?: return null
        val pixels = BottleGlassware.sheet(ready.file) ?: return null
        val unit = (Ready.BOTTOM - ready.top) / model.height
        val place = Place(
            Ready.WIDTH, ready.top, Ready.BOTTOM, model.radius * unit, model.neck * unit,
            ready.top + model.shoulder[0] * unit, ready.top + model.shoulder[1] * unit,
        )
        val (w, h) = model.size(min(1f, unit * density / ware.density)) ?: return null
        val plates = placed(listOf("L", "G", "a").map { ware.layer(it, model, sheet, w, h) }, model, place, ready.top, density)
        val columns = plates[0].width
        val lines = plates[0].height
        val alpha = pixels.channel(3)
        return Blank(
            light = (0..2).map { (pixels.light(it) * alpha).scaled(columns, lines) },
            alpha = alpha.scaled(columns, lines).clipped(0f, 1f), cover = plates[2], onPaper = plates[0], onGilt = plates[1],
            scale = unit * density, eye = (ready.top + (model.height - BottleGlassware.MARGIN) / 2 * unit) * density,
        )
    }

    /** From the glassmaker's outline to the bottle asked for, height by height. The last of `film` is what the glass covers. */
    private fun placed(film: List<BottlePlate>, model: BottleGlassware.Model, place: Place, mouth: Float, density: Float): List<BottlePlate> {
        val cover = film.last()
        val w = cover.width
        val h = cover.height
        val throat = place.neck / model.neck
        val margin = BottleGlassware.MARGIN
        val across = w / (2 * model.half)
        val down = h / (model.height + 2 * margin)
        val from = model.shoulder[0]
        val to = model.shoulder[1]
        val columns = (place.width * density).roundToInt()
        val lines = (300 * density).roundToInt()
        val rows = FloatArray(lines)
        val offsets = FloatArray(lines)
        val steps = FloatArray(lines)
        for (line in 0 until lines) {
            val y = (line + 0.5f) / density
            val depth = when {
                y <= place.shoulderStart -> (y - mouth) * from / (place.shoulderStart - mouth)
                y <= place.shoulderEnd -> from + (y - place.shoulderStart) * (to - from) / (place.shoulderEnd - place.shoulderStart)
                else -> to + (y - place.shoulderEnd) * (model.height - to) / (place.bottom - place.shoulderEnd)
            }
            val row = (depth + margin) * down - 0.5f
            val real = cover.rowSum(row.roundToInt().coerceIn(0, h - 1)) / across / 2
            val half = if (real <= model.neck) real * throat
            else place.neck + (real - model.neck) * (place.radius - place.neck) / (model.radius - model.neck)
            val step = across / ((if (real > 1) half / real else throat) * density)
            rows[line] = row
            offsets[line] = (0.5f - columns / 2f) * step + w / 2f - 0.5f
            steps[line] = step
        }
        return film.map { it.resampled(columns, rows, offsets, steps) }
    }

    /**
     * Red, green, blue, alpha, light on paper, light on gilt, cover: the glass, the drink and the
     * foil in their colours, still in the outline of the model.
     */
    private fun coloured(bottle: Bottle, ware: BottleGlassware, model: BottleGlassware.Model, sheet: BottlePixels, width: Int, height: Int): List<BottlePlate> {
        fun layer(name: String) = ware.layer(name, model, sheet, width, height)
        val cover = layer("a")
        val clear = layer("t0")
        val mirror = layer("r0")
        val warm = layer("cr")
        val cool = layer("cb")
        val glassNear = layer("g1")
        val glassFar = layer("g2")
        val drinkNear = layer("l1")
        val drinkFar = layer("l2")
        val inside = layer("ri")
        val insideGlass = layer("rg")
        val insideDrink = layer("rl")
        // The light that crosses is not a single ray: the more a colour stops, the shorter the ways
        // that still bring any. The sheets hold two such lengths, for a pale and a dark one.
        fun share(stop: Float, pale: Float, dark: Float) = min(1f, max(-0.5f, ln(max(stop, 1e-6f) / pale) / ln(dark / pale)))
        val outside = listOf(mirror * warm, mirror * ((warm + cool) * -1f + 3f).clipped(0f, 3f), mirror * cool)
        val through = mutableListOf<BottlePlate>()
        val back = mutableListOf<BottlePlate>()
        for (colour in 0..2) {
            val glass = bottle.glass[colour]
            val drink = bottle.drink[colour]
            val g = share(glass, 0.05f, 0.35f)
            val d = share(drink, 0.004f, 0.04f)
            val stopped = BottlePlate.blend(
                glassNear to glass * (1 - g), glassFar to glass * g, drinkNear to drink * (1 - d), drinkFar to drink * d,
            )
            through += clear * stopped.clipped(0f, 60f).decay
            back += outside[colour] + inside * BottlePlate.blend(insideGlass to glass, insideDrink to drink).decay
        }
        // A clear glass lets the page through; a tinted one is lit from behind by the studio.
        val faintest = through[0].zip(through[1]) { a, b -> min(a, b) }.zip(through[2]) { a, b -> min(a, b) }
        var see = faintest.map { light ->
            val ramp = min(1f, max(0f, (light - 0.4f) / 0.46f))
            ramp * ramp * (3 - 2 * ramp) * 0.97f
        }
        val fit = model.neck / ware.closureNeck
        val scale = width / (2 * model.half)
        val plug = bottle.closure.plug
        val picture = ware.closures["plug"]
        val piece = if (plug == null) null else piece("plug", ware, scale * fit)
        if (plug != null && picture != null && piece != null) {
            val solid = BottlePlate(width, height)
            val x = (width - piece.alpha.width) / 2
            val y = ((BottleGlassware.MARGIN - picture.over * fit) * scale).roundToInt()
            solid.replace(x, y, piece.alpha)
            val tone = BottlePixels.light(plug)
            for (colour in 0..2) {
                val cork = BottlePlate(width, height)
                cork.replace(x, y, (piece.black[colour] + piece.white[colour] * tone[colour]) * exp(-bottle.glass[colour] * 5))
                through[colour] = through[colour].under(cork, solid)
            }
            see = see * solid.complement
        }
        val lit = see.complement
        val light = (0..2).map { back[it] + through[it].clipped(0f, 1.05f) * lit * 0.95f }
        val alpha = cover * lit
        when (val closure = bottle.closure) {
            is Closure.Foil -> dress(light, alpha, ware, model, sheet, closure.length, closure.colour, closure.metal, closure.band, false)
            is Closure.Wax -> dress(light, alpha, ware, model, sheet, closure.length, closure.colour, 0f, null, true)
            else -> Unit
        }
        return light + listOf(alpha, layer("L"), layer("G"), cover)
    }

    /** The foil pressed on the neck, cut `length` millimetres down. */
    private fun dress(
        light: List<BottlePlate>, alpha: BottlePlate, ware: BottleGlassware, model: BottleGlassware.Model, sheet: BottlePixels,
        length: Float, colour: Int, metal: Float, band: Band?, drips: Boolean,
    ) {
        val photographed = model.foil ?: return
        val tile = model.tiles["f"] ?: return
        val whole = model.tiles["a"] ?: return
        val w = alpha.width
        val across = w.toFloat() / whole[2]
        val down = alpha.height.toFloat() / whole[3]
        val side = ((w - tile[2] * across) / 2).roundToInt()
        val width = w - 2 * side
        val height = min(alpha.height, (tile[3] * down).roundToInt())
        val scale = down * ware.density
        fun layer(name: String) = ware.layer(name, model, sheet, width, height)
        val cover = layer("f")
        val black = BottlePlate.blend(layer("b0") to 1 - metal, layer("b1") to metal)
        val white = BottlePlate.blend(layer("d0") to 1 - metal, layer("d1") to metal)
        val foot = min(length, photographed - 2)
        // Seen from the height of the body, the round edge of the foil climbs in the middle.
        val round = FloatArray(width) { column ->
            val x = (column + 0.5f - width / 2f) / scale / (model.neck * 1.08f)
            val climb = -(model.height / 2 - foot) * model.neck / DISTANCE * sqrt(max(0f, 1 - x * x))
            if (!drips) climb else climb + 1.6f + 1.5f * sin(x * 5.3f + 0.6f) + 1.1f * sin(x * 11 + 2.1f)
        }
        val tone = BottlePixels.light(colour)
        val trim = band?.let { BottlePixels.light(it.colour) }
        for (line in 0 until alpha.height) {
            val y = (line + 0.5f) / scale - BottleGlassware.MARGIN
            if (y >= foot + 12) break
            for (column in 0 until width) {
                val at = line * w + side + column
                /** 1 above the edge set `rise` millimetres over the foot, 0 under it. */
                fun above(rise: Float) = min(1f, max(0f, round[column] * scale + (foot - rise - y) * scale + 0.5f))
                // The shade the foil drops on the glass, just under its edge.
                val depth = min(20f, max(0f, y - foot - round[column]))
                val shade = 1 - 0.5f * exp(-depth / 1.4f)
                if (line >= height) {
                    for (index in 0..2) light[index].values[at] *= shade
                    continue
                }
                val here = line * width + column
                val kept = above(0f)
                val held = 1 - kept * cover.values[here]
                val paint = band?.let { above(it.from) - above(it.to) } ?: 0f
                for (index in 0..2) {
                    val hue = tone[index] + if (trim != null) (trim[index] - tone[index]) * paint else 0f
                    val leaf = kept * (black.values[here] + hue * white.values[here])
                    light[index].values[at] = light[index].values[at] * shade * held + leaf
                }
                alpha.values[at] = alpha.values[at] * held + kept * cover.values[here]
            }
        }
    }

    /** The light of the piece painted black, and what white paint adds to it. */
    private class Piece(val black: List<BottlePlate>, val white: List<BottlePlate>, val alpha: BottlePlate)

    /** A closure at `scale` pixels to the millimetre; a cap `length` long keeps its thread and its ring. */
    private fun piece(name: String, ware: BottleGlassware, scale: Float, length: Float? = null): Piece? {
        val picture = ware.closures[name] ?: return null
        val sheet = ware.sheet("closures") ?: return null
        val rect = picture.rect
        val w = (picture.half * scale).roundToInt() * 2
        val h = ((picture.over + picture.bottom) * scale).roundToInt()
        if (w <= 2 || h <= 2) return null
        fun plate(band: Int, channel: Int): BottlePlate {
            val kept = sheet.channel(channel, rect[0], rect[1] + band * rect[3], rect[2], rect[3]).scaled(w, h)
            if (length == null) return kept
            // 17 mm of thread at the top, 6 of ring at the foot, plain metal between them.
            val long = picture.bottom - 2
            val cut = max(26f, length)
            val rows = FloatArray(((picture.over + cut + 2) * scale).roundToInt()) { line ->
                val y = (line + 0.5f) / scale - picture.over
                val from = 17f
                val to = cut - 6
                val read = if (y < from) y else if (y > to) y - cut + long else from + (y - from) * (long - 6 - from) / (to - from)
                (read + picture.over) * scale - 0.5f
            }
            return kept.resampled(w, rows, FloatArray(rows.size), FloatArray(rows.size) { 1f })
        }
        fun lit(band: Int) = (0..2).map { channel -> plate(band, channel).map { val kept = min(1f, max(0f, it)); kept * kept * 6 } }
        return Piece(lit(0), lit(1), plate(2, 1).clipped(0f, 1f))
    }

    /**
     * Puts what closes the bottle on its mouth. `throat` is the pixels in a millimetre of the
     * closure, `neck` in a millimetre down the neck. Gives back the alpha it leaves.
     */
    private fun close(
        closure: Closure, ware: BottleGlassware, throat: Float, neck: Float, mouth: Float, light: MutableList<BottlePlate>, alpha: BottlePlate,
    ): BottlePlate {
        val fitting = closure.fitting ?: return alpha
        val picture = ware.closures[fitting.name] ?: return alpha
        val length = (closure as? Closure.Screw)?.let { it.length * neck / throat }
        val piece = piece(fitting.name, ware, throat, length) ?: return alpha
        val x = (alpha.width - piece.alpha.width) / 2
        val y = (mouth - picture.over * throat).roundToInt()
        val solid = BottlePlate(alpha.width, min(alpha.height, y + piece.alpha.height + (6 * throat).toInt() + 1))
        solid.replace(x, y, piece.alpha)
        if (length != null) {
            // The glass was photographed with the lip of a cork, wider than a screw cap: it goes under it.
            val hidden = BottlePlate(alpha.width, min(alpha.height, max(1, (mouth + (max(26f, length) - 1) * throat).toInt())))
            alpha.replace(0, 0, hidden)
            for (index in 0..2) light[index].replace(0, 0, hidden)
        }
        // The shade it drops on the glass below.
        val shade = (solid.blurred(0.9f * throat).shifted(0, (1.4f * throat).roundToInt()) - solid).clipped(0f, 1f) * -0.6f + 1f
        val tone = BottlePixels.light(fitting.colour)
        for (index in 0..2) {
            val paint = BottlePlate(solid.width, solid.height)
            paint.replace(x, y, piece.black[index] + piece.white[index] * tone[index])
            val part = light[index].cropped(0, 0, solid.width, solid.height)
            light[index].replace(0, 0, (part * shade).under(paint, solid))
        }
        alpha.replace(0, 0, alpha.cropped(0, 0, solid.width, solid.height).under(solid, solid))
        return alpha
    }

    /**
     * The bottle with its papers. `relief` is drawn over the glass and under the papers, over the
     * whole drawing: what is moulded in the glass.
     */
    fun picture(subject: Subject, papers: List<Paper>, relief: Bitmap?, density: Float): Bitmap? {
        val blank = blank(subject, density) ?: return null
        val light = blank.light.map { it.copy() }.toMutableList()
        var alpha = blank.alpha.copy()
        if (relief != null) {
            val pixels = BottlePixels.of(relief, alpha.width, alpha.height)
            val cover = pixels.channel(3) * blank.cover
            for (index in 0..2) light[index] = light[index].under(pixels.light(index) * cover, cover)
            alpha = alpha.under(cover, cover)
        }
        for (paper in papers) lay(paper, blank, density, light, alpha)
        return BottlePixels.picture(light, alpha)
    }

    /** Wraps a paper round the glass and lights it. */
    private fun lay(paper: Paper, blank: Blank, density: Float, light: List<BottlePlate>, alpha: BottlePlate) {
        val pixels = BottlePixels.of(paper.image)
        val scale = blank.scale
        val middle = alpha.width / 2f
        val rectTop = paper.rect.top * density
        val rectHeight = paper.rect.height() * density
        val rectWidth = paper.rect.width() * density
        val room = ceil(3 * scale).toInt() + 2
        val left = max(0, (middle - rectWidth / 2).toInt() - room)
        val right = min(alpha.width, (middle + rectWidth / 2).toInt() + room)
        val top = max(0, rectTop.toInt() - room)
        val bottom = min(alpha.height, (rectTop + rectHeight).toInt() + room)
        if (right <= left + 4 || bottom <= top + 4) return
        val w = right - left
        val h = bottom - top
        // Where each column of the picture falls on the flat paper, and how much closer the camera
        // sees it there than at the edge of the glass.
        val far = DISTANCE * scale
        val places = FloatArray(w)
        val nearer = FloatArray(w)
        for (column in 0 until w) {
            val x = left + column + 0.5f - middle
            val wrap = paper.wrap
            if (wrap == null) {
                places[column] = (x / rectWidth + 0.5f) * pixels.width + 0.5f
                nearer[column] = 1f
                continue
            }
            val radius = wrap.radius * density
            val angle = asin(min(1f, max(-1f, x / radius)))
            val zoom = far / (far - radius * cos(angle))
            val turn = x / (radius * zoom)
            places[column] = if (abs(turn) >= 1) 0f else (asin(turn) / (2 * wrap.reach) + 0.5f) * pixels.width + 0.5f
            nearer[column] = zoom
        }
        val read = pixels.height / rectHeight
        val columns = FloatArray(w) { it.toFloat() }
        val offsets = FloatArray(w) { ((top + 0.5f - blank.eye) / nearer[it] + blank.eye - rectTop) * read + 0.5f }
        val steps = FloatArray(w) { read / nearer[it] }
        fun part(plate: BottlePlate) = plate.cropped(left, top, w, h)
        val glass = part(blank.cover)
        fun wrapped(plate: BottlePlate): BottlePlate {
            // A clear hair round the paper, so its cut is as fine as the rest.
            val bordered = BottlePlate(plate.width + 2, plate.height + 2).also { it.replace(1, 1, plate) }
            return bordered.gathered(places).transposed.resampled(h, columns, offsets, steps).transposed * glass
        }
        val flat = pixels.channel(3)
        val cover = wrapped(flat)
        val ink = (0..2).map { wrapped(pixels.light(it) * flat) }
        val gilt = paper.gilt?.let { wrapped(leaf(pixels, it) * flat) }
        val mirrored = part(blank.onGilt)
        val lit = studio(part(blank.onPaper), cover) ?: return
        // The cut of the paper catches the light on the left; its grain shows from close by.
        val cut = (cover - cover.shifted(1, 1)).clipped(-1f, 1f)
        val grain = grain(w, h, scale)
        var relief = BottlePlate.blend(grain to 1f, cut to if (paper.matter == Matter.PRINT) 0f else 0.22f) + 1f
        var shine: BottlePlate? = null
        if (gilt != null) {
            val soft = gilt.blurred(0.16f * scale)
            val slope = (soft.shifted(-1, 0) - soft.shifted(1, 0)) * 0.4f + (soft.shifted(0, -1) - soft.shifted(0, 1)) * 0.5f
            val pressed = (slope * (scale * 0.9f)).clipped(-1f, 1f)
            relief = relief + pressed * gilt.complement * -0.16f
            shine = ((mirrored.blurred(0.9f * scale) * 0.95f + pressed * 0.3f + 0.17f) * (grain * 7f + 1f)).clipped(0.03f, 3f)
        }
        val share = lit * relief
        val gloss = mirrored * cover * 0.012f
        val laid = (0..2).map { ink[it] * share * PAPER_WARMTH[it] + gloss }.toMutableList()
        if (gilt != null && shine != null) {
            val hue = BottlePixels.light(0xDAAC5C)
            // On a white paper, leaf stays darker than the paper, or thin type goes.
            val luma = BottlePlate.blend(ink[0] to 1 / 3f, ink[1] to 1 / 3f, ink[2] to 1 / 3f)
            val weight = (cover - gilt).clipped(0f, 1f).blurred(1.6f * scale)
            val around = (luma * gilt.complement).blurred(1.6f * scale)
            val pale = around.zip(weight) { a, b -> min(1f, max(0f, (a / (b + 1e-3f) - 0.35f) / 0.3f)) }
            for (index in 0..2) {
                val tint = sqrt(hue[index]) * GOLD_TINT[index]
                val before = laid[index]
                laid[index] = BottlePlate(w, h, FloatArray(w * h) {
                    val gold = shine.values[it] * tint
                    val limit = lit.values[it] * GOLD_LIMIT[index] + 0.012f
                    val kept = min(gold, gold * (1 - pale.values[it]) + limit * pale.values[it])
                    before.values[it] * (1 - gilt.values[it]) + kept * gilt.values[it]
                })
            }
        }
        // The shade the paper casts on the glass round it.
        val drop = max(1f, 0.45f * scale)
        val depth = if (paper.matter == Matter.PRINT) 0f else -0.55f
        val shade = (cover.blurred(0.55f * scale).shifted((drop * 0.6f).roundToInt(), (drop * 1.2f).roundToInt()) - cover)
            .clipped(0f, 1f) * depth + 1f
        for (index in 0..2) light[index].replace(left, top, (part(light[index]) * shade).under(laid[index], cover))
        alpha.replace(left, top, part(alpha).under(cover, cover))
    }

    private val PAPER_WARMTH = floatArrayOf(1.035f, 1f, 0.96f)
    private val GOLD_TINT = floatArrayOf(1.1f, 1.02f, 0.92f)
    private val GOLD_LIMIT = floatArrayOf(0.56f, 0.37f, 0.13f)

    /** The light of the studio on a paper, evened: a room lights the far side of a label too. */
    private fun studio(measured: BottlePlate, cover: BottlePlate): BottlePlate? {
        val seen = (0 until cover.count step 13).filter { cover.values[it] > 0.5f }.map { measured.values[it] }.sorted()
        if (seen.isEmpty()) return null
        val bright = max(0.05f, seen[min(seen.size - 1, seen.size * 4 / 5)])
        return measured.map {
            val lit = min(8f, max(1e-3f, it * 0.98f / bright)).pow(0.72f)
            // Over a white paper, light rolls off rather than burns.
            min(0.8f, lit) + 0.35f * (1 - exp(-min(8f, max(0f, lit - 0.8f)) / 0.35f))
        }
    }

    /**
     * A bottle whose label turns: its glass stays still, and so does the shade the label passes
     * under. The height the camera stood at and how far, in units of the drawing.
     */
    class Turntable(val glass: Bitmap, val shade: Bitmap, val eye: Float, val distance: Float)

    fun turntable(bottle: Bottle, density: Float): Turntable? {
        val blank = blank(bottle, density) ?: return null
        val glass = BottlePixels.picture(blank.light, blank.alpha)
        // The barrel alone says how bright the light is; the neck is never papered.
        val barrel = blank.cover.copy()
        barrel.values.fill(0f, 0, min(barrel.height, (bottle.place.shoulderEnd * density).toInt()) * barrel.width)
        val lit = studio(blank.onPaper, barrel) ?: return null
        // Laid over the paper as a black veil, thick where little light comes.
        val veil = lit.map { 1 - min(1f, max(1e-3f, it)).pow(1 / 2.2f) } * blank.cover
        val black = BottlePlate(lit.width, lit.height)
        return Turntable(glass, BottlePixels.picture(listOf(black, black, black), veil), blank.eye / density, DISTANCE * blank.scale / density)
    }

    /** What of a flat label is printed in gold: the pixels near its gold ink. */
    private fun leaf(pixels: BottlePixels, colour: Int): BottlePlate {
        val red = pixels.channel(0)
        val green = pixels.channel(1)
        val blue = pixels.channel(2)
        val hue = floatArrayOf((colour shr 16 and 255) / 255f, (colour shr 8 and 255) / 255f, (colour and 255) / 255f)
        return BottlePlate(pixels.width, pixels.height, FloatArray(red.count) {
            val r = red.values[it] - hue[0]
            val g = green.values[it] - hue[1]
            val b = blue.values[it] - hue[2]
            min(1f, max(0f, 1 - sqrt(r * r + g * g + b * b) * 255 / 75))
        })
    }

    /** The gold of a label's inks, when one is a gold. */
    fun gold(inks: List<Int>): Int? = inks.firstOrNull { hex ->
        val r = hex shr 16 and 255
        val g = hex shr 8 and 255
        val b = hex and 255
        r > g && g > b && r - b > 70 && r < 230 && g.toDouble() / r > 0.68
    }

    /** Noise of one spread, the same at each launch. */
    private val noise: BottlePlate by lazy {
        var state = 0x9E3779B97F4A7C15uL
        BottlePlate(256, 256, FloatArray(256 * 256) {
            state = state xor (state shl 13)
            state = state xor (state shr 7)
            state = state xor (state shl 17)
            (state shr 40).toFloat() / (1 shl 24) * 2 - 1
        })
    }

    /** The grain's tile is the same for every paper at one scale. */
    private val grains = LruCache<Float, BottlePlate>(4)

    /** Fibres and clouds of a laid paper, about 2 % of its light. */
    private fun grain(width: Int, height: Int, scale: Float): BottlePlate {
        fun even(plate: BottlePlate): BottlePlate {
            var sum = 0f
            for (value in plate.values) sum += value * value
            return plate * (1 / max(1e-6f, sqrt(sum / plate.count)))
        }
        val tile = grains.get(scale) ?: BottlePlate.blend(
            even(noise.blurred(max(0.6f, 0.22f * scale))) to 0.018f, even(noise.blurred(1.4f * scale)) to 0.012f,
        ).also { grains.put(scale, it) }
        val result = BottlePlate(width, height)
        for (y in 0 until height step tile.height) for (x in 0 until width step tile.width) result.replace(x, y, tile)
        return result
    }
}
