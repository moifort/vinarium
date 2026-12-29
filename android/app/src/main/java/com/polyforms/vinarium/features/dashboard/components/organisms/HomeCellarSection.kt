package com.polyforms.vinarium.features.dashboard.components.organisms

import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.group
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.polyforms.vinarium.PreviewSurface
import com.polyforms.vinarium.features.cellar.CaveOpening
import com.polyforms.vinarium.features.cellar.components.organisms.BottlePile
import com.polyforms.vinarium.features.dashboard.DashboardCellar
import com.polyforms.vinarium.features.dashboard.DashboardCellar.BottleGroup
import com.polyforms.vinarium.features.dashboard.DashboardCellar.LegendRow
import com.polyforms.vinarium.features.dashboard.DashboardCellar.LegendRow.Slot
import com.polyforms.vinarium.features.dashboard.DashboardFixtures
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.compact
import com.polyforms.vinarium.shared.components.organisms.ellipticalGradient
import com.polyforms.vinarium.shared.components.styles.Symbol
import com.polyforms.vinarium.shared.components.styles.Vinarium
import com.polyforms.vinarium.shared.components.styles.plainClickable
import com.polyforms.vinarium.shared.day
import com.polyforms.vinarium.shared.spokenDay
import java.text.NumberFormat
import kotlin.math.min
import kotlin.math.roundToInt

private val secondaryInk: Color
    @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) Color(0xFFB4B2B7) else Color(0xFF706970)
private val vintageAccent: Color
    @Composable @ReadOnlyComposable get() = if (Vinarium.colors.isDark) Color(0xFFF17B96) else Color(0xFF8B2442)
private val tileShape = RoundedCornerShape(19.dp)
private val turn = CubicBezierEasing(0.33f, 0f, 0.2f, 1f)

private fun grouped(value: Int) = NumberFormat.getIntegerInstance().format(value)

/**
 * What the cellars hold: how it is shared out, the free slots and the harvests (`HomeCellarSection.swift`).
 * The filter belongs to these three tiles alone; the rest of the home goes on describing the household.
 */
@Composable
fun HomeCellarSection(cellars: List<DashboardCellar>, modifier: Modifier = Modifier, onConfigure: (DashboardCellar.Setup) -> Unit, onCapacity: (CaveOpening) -> Unit) {
    var selectedID by rememberSaveable { mutableStateOf<String?>(null) }
    val selected = if (cellars.size > 1) cellars.firstOrNull { it.id == selectedID } else null
    val household = remember(cellars) { DashboardCellar.Inventory.combined(cellars) }
    val current = cellars.singleOrNull() ?: selected
    val inventory = current?.inventory ?: household
    Column(modifier.padding(top = if (cellars.size > 1) 10.dp else 20.dp), Arrangement.spacedBy(7.dp)) {
        if (cellars.size > 1) Pills(cellars, selected?.id) { selectedID = it }
        // Every filter's legend takes its room, so none moves the ring.
        val legends = remember(cellars) { (cellars.map { it.inventory.legend } + listOf(household.legend)).distinct() }
        Tiles(
            Modifier.padding(horizontal = 20.dp),
            { DistributionTile(inventory, legends) },
            {
                val setup = current?.pendingSetup
                if (setup != null) ConfigureCellarTile { onConfigure(setup) } else CapacityTile(inventory, current?.isOpen == true) {
                    onCapacity(DashboardCellar.caveOpening(selected, inventory))
                }
            },
            { VintageTile(inventory, household.vintages.keys.sorted(), selected?.id) },
        )
    }
}

@Composable
private fun Pills(cellars: List<DashboardCellar>, selectedID: String?, onSelect: (String?) -> Unit) = Row(
    Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 20.dp), Arrangement.spacedBy(8.dp),
) {
    for ((id, name) in listOf(null to L("Toutes")) + cellars.map { it.id to (it.name ?: L("Cave principale")) }) {
        val isActive = id == selectedID
        val requester = remember { BringIntoViewRequester() }
        LaunchedEffect(isActive) { if (isActive) requester.bringIntoView() }
        val ground by animateColorAsState(if (!isActive) homeTile else if (Vinarium.colors.isDark) Color(0xFFA73451) else Color(0xFF8B2442), tween(400, easing = turn), label = "pill")
        Box(Modifier.bringIntoViewRequester(requester).height(44.dp).plainClickable(role = Role.Tab) { onSelect(id) }.semantics { this.selected = isActive }, Alignment.Center) {
            Text(
                name, Modifier.background(ground, CircleShape).padding(horizontal = 12.dp, vertical = 7.dp), fontSize = 14.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold,
                letterSpacing = (-0.3).sp, color = if (isActive) Color.White else Vinarium.colors.label, maxLines = 1,
            )
        }
    }
}

/** The ring's tile on the left, as tall as the two others stacked; a large text puts the three under one another. */
@Composable
private fun Tiles(modifier: Modifier, distribution: @Composable () -> Unit, capacity: @Composable () -> Unit, vintages: @Composable () -> Unit) {
    if (LocalDensity.current.fontScale > 1.3f) return Column(modifier, Arrangement.spacedBy(10.dp)) {
        distribution()
        capacity()
        vintages()
    }
    Layout(listOf(distribution, capacity, vintages), modifier.fillMaxWidth()) { (left, top, bottom), constraints ->
        val gap = 10.dp.roundToPx()
        val width = (constraints.maxWidth - gap) / 2
        val least = top.first().minIntrinsicHeight(width)
        val last = bottom.first().minIntrinsicHeight(width)
        val height = maxOf(left.first().minIntrinsicHeight(width), least + gap + last)
        // Half of the height each, unless one needs more.
        val upper = maxOf(least, (height - gap) / 2).coerceAtMost(height - gap - last)
        val tiles = listOf(left.first().measure(Constraints.fixed(width, height)), top.first().measure(Constraints.fixed(width, upper)), bottom.first().measure(Constraints.fixed(width, height - gap - upper)))
        layout(constraints.maxWidth, height) {
            tiles[0].place(0, 0)
            tiles[1].place(width + gap, 0)
            tiles[2].place(width + gap, upper + gap)
        }
    }
}

@Composable
private fun TileTitle(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier, style = Vinarium.type.callout.copy(fontWeight = FontWeight.SemiBold), color = Vinarium.colors.label, maxLines = 1, overflow = TextOverflow.Ellipsis)

private val BottleGroup.label: String
    get() = when (this) {
        BottleGroup.RED -> L("Rouges")
        BottleGroup.WHITE -> L("Blancs")
        BottleGroup.ROSE -> L("Rosés")
        BottleGroup.SPARKLING -> L("Bulles")
        BottleGroup.UNCLASSIFIED -> L("Sans teinte")
        BottleGroup.SPIRITS -> L("Spiritueux")
        BottleGroup.BEERS -> L("Bières")
        BottleGroup.OTHERS -> L("Autres")
    }

/** The first kind keeps its group's colour, the next ones are shades of it. */
private fun colorOf(slot: Slot, isDark: Boolean): Color {
    fun pair(light: Long, dark: Long) = Color(if (isDark) dark else light)
    fun of(group: BottleGroup) = when (group) {
        BottleGroup.RED -> pair(0xFF8B1E3C, 0xFFCB4766)
        BottleGroup.WHITE -> pair(0xFFD5A548, 0xFFE6BB60)
        BottleGroup.ROSE -> pair(0xFFED9488, 0xFFF5A298)
        BottleGroup.SPARKLING -> pair(0xFF82ADBF, 0xFF98C4DA)
        BottleGroup.UNCLASSIFIED -> pair(0xFF8A8A8E, 0xFF98989F)
        BottleGroup.SPIRITS -> pair(0xFF7450AD, 0xFFB69AEF)
        BottleGroup.BEERS -> pair(0xFF168268, 0xFF54C79B)
        BottleGroup.OTHERS -> pair(0xFF7A5C48, 0xFFB08968)
    }
    return when (slot) {
        is Slot.Group -> of(slot.group)
        is Slot.OtherKinds -> pair(0xFFA19BA8, 0xFF77737D)
        is Slot.Kind -> if (slot.group == BottleGroup.BEERS) when (slot.rank) {
            0 -> of(slot.group)
            1 -> pair(0xFF7CC4AC, 0xFF2B8466)
            2 -> pair(0xFF0C4F40, 0xFFB2ECD3)
            3 -> pair(0xFF9DBB4E, 0xFFB9D567)
            else -> pair(0xFF4A9FA6, 0xFF58B3C0)
        } else when (slot.rank) {
            0 -> of(slot.group)
            1 -> pair(0xFFB59BE0, 0xFF7657BD)
            2 -> pair(0xFF45307A, 0xFFE2D5FB)
            3 -> pair(0xFFC478BD, 0xFFD987D0)
            else -> pair(0xFF7F88D6, 0xFF7F8BEE)
        }
    }
}

@Composable
private fun DistributionTile(inventory: DashboardCellar.Inventory, legends: List<List<LegendRow>>) {
    val total = inventory.bottleCount
    Column(Modifier.background(homeTile, tileShape).padding(14.dp)) {
        TileTitle(L("Répartition"))
        Box(Modifier.align(Alignment.CenterHorizontally).padding(vertical = 8.5.dp).size(114.dp).semantics(mergeDescendants = true) {}, Alignment.Center) {
            Ring(inventory, total)
            Column(Modifier.width(73.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(grouped(total), fontSize = if (total >= 10_000) 24.sp else 28.sp, lineHeight = 34.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-1).sp, color = Vinarium.colors.label, maxLines = 1, softWrap = false)
                Text(if (total == 1) L("bouteille") else L("bouteilles"), style = Vinarium.type.caption, color = secondaryInk, maxLines = 1)
            }
        }
        Box {
            for (legend in legends) if (legend != inventory.legend) Legend(legend, Modifier.graphicsLayer { alpha = 0f }.clearAndSetSemantics {})
            Legend(inventory.legend)
        }
    }
}

@Composable
private fun Legend(rows: List<LegendRow>, modifier: Modifier = Modifier) = Column(modifier, Arrangement.spacedBy(4.dp)) {
    val style = TextStyle(Vinarium.colors.label, 14.sp, lineHeight = 17.sp)
    for (row in rows) Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(7.dp), Alignment.CenterVertically) {
        Box(Modifier.size(9.dp).background(colorOf(row.slot, Vinarium.colors.isDark), CircleShape))
        val label = when (val slot = row.slot) {
            is Slot.Group -> slot.group.label
            is Slot.Kind -> row.kind?.label.orEmpty()
            is Slot.OtherKinds -> L("Autres types")
        }
        Text(label, Modifier.weight(1f), style = style)
        Text(grouped(row.count), style = style.copy(fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum"))
    }
}

/**
 * One arc per slot, empty ones included: a slot the next cellar lacks closes in place, and the others
 * slide to their new share.
 */
@Composable
private fun Ring(inventory: DashboardCellar.Inventory, total: Int) {
    val counts = inventory.legend.associate { it.slot.arc to it.count }
    val isDark = Vinarium.colors.isDark
    val empty = Vinarium.colors.secondaryLabel.copy(alpha = 0.2f)
    val spans = Slot.ring.map { animateFloatAsState(if (total == 0) 0f else 360f * (counts[it] ?: 0) / total, tween(400, easing = turn), label = "arc") }
    Canvas(Modifier.fillMaxSize().clearAndSetSemantics {}) {
        val width = size.width * 0.1f
        fun arc(color: Color, start: Float, span: Float) {
            if (span <= 0.01f) return
            // A thin gap at each end that closes on a full circle.
            val space = maxOf(0f, minOf(1.8f, span / 4, (360 - span) / 4))
            drawArc(color, start - 90 + space, span - 2 * space, useCenter = false, Offset(width / 2, width / 2), Size(size.width - width, size.height - width), style = Stroke(width))
        }
        if (total == 0) arc(empty, 0f, 360f)
        var start = 0f
        spans.forEachIndexed { index, span ->
            arc(colorOf(Slot.ring[index], isDark), start, span.value)
            start += span.value
        }
    }
}

@Composable
private fun ConfigureCellarTile(onTap: () -> Unit) {
    val isDark = Vinarium.colors.isDark
    val surface = if (isDark) Color(0xFF38252F) else Color(0xFFF5E9EE)
    val accent = if (isDark) Color(0xFFF0B4C6) else Color(0xFF8B2442)
    Column(
        Modifier.clip(tileShape).background(surface).glow(Color(0x369F6077), 0.02f, 0.02f, 0.9f).clickable(role = Role.Button, onClick = onTap).heightIn(min = 133.dp)
            .padding(horizontal = 14.dp, vertical = 16.dp),
        Arrangement.SpaceBetween,
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box {
                Icon(Symbol("square.grid.3x3.fill"), null, Modifier.size(36.dp), tint = accent)
                Box(Modifier.align(Alignment.BottomEnd).offset(4.dp, 4.dp).size(21.dp).background(surface, CircleShape).padding(1.5.dp).background(accent, CircleShape), Alignment.Center) {
                    Icon(Symbol("plus"), null, Modifier.size(14.dp), tint = surface)
                }
            }
            Spacer(Modifier.weight(1f))
            Icon(Symbol("chevron.right"), null, Modifier.size(21.dp), tint = accent.copy(alpha = 0.75f))
        }
        TileTitle(L("Configurer une cave"), Modifier.padding(top = 12.dp))
    }
}

/** A soft oval of light, placed by its share of the tile. */
private fun Modifier.glow(color: Color, x: Float, y: Float, reach: Float) =
    drawBehind { ellipticalGradient(listOf(0f to color, 1f to color.copy(alpha = 0f)), Offset(size.width * x, size.height * y), size.width * reach, size.height * reach) }

/** The free slots, or how many bottles a cellar without slots holds. */
@Composable
private fun CapacityTile(inventory: DashboardCellar.Inventory, isOpen: Boolean, onTap: () -> Unit) {
    val figure = if (isOpen) inventory.slotless else inventory.free
    val caption = when {
        isOpen -> if (figure == 1) L("bouteille") else L("bouteilles")
        else -> if (figure == 1) L("place libre") else L("places libres")
    }
    Column(
        Modifier.clip(tileShape).background(if (Vinarium.colors.isDark) Color(0xFF641C35) else Color(0xFF8B2442)).glow(Color(0x4AFA8798), 0.92f, -0.26f, 0.8f).plainClickable(onClick = onTap).heightIn(min = 133.dp)
            .padding(horizontal = 14.dp, vertical = 12.dp),
        Arrangement.SpaceBetween,
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(grouped(figure), Modifier.alignByBaseline(), fontSize = 28.sp, lineHeight = 34.sp, fontWeight = FontWeight.Bold, letterSpacing = (-1).sp, color = Color.White, maxLines = 1)
            Text(caption, Modifier.alignByBaseline(), style = Vinarium.type.subheadline.copy(fontWeight = FontWeight.Medium, letterSpacing = (-0.4).sp), color = Color.White)
        }
        // The dots only fade when they change.
        Crossfade(Triple(isOpen, inventory.occupied, inventory.capacity), label = "rack") { (open, occupied, capacity) ->
            if (open) return@Crossfade BottlePile(lit = Color.White.copy(alpha = 0.87f), rest = Color.White.copy(alpha = 0.3f))
            Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Rack(occupied, capacity)
                val spoken = if (occupied == 1) L("1 occupée sur %lld", capacity) else L("%lld occupées sur %lld", occupied, capacity)
                Text(
                    "${grouped(occupied)}/${grouped(capacity)}", Modifier.fillMaxWidth().clearAndSetSemantics { contentDescription = spoken },
                    fontSize = 10.sp, lineHeight = 13.sp, textAlign = TextAlign.End, color = Color.White.copy(alpha = 0.87f), maxLines = 1,
                )
            }
        }
    }
}

/**
 * One dot per slot while legible. A larger cellar shows a proportional sample that keeps its last free
 * slot and its first bottle visible.
 */
@Composable
private fun Rack(occupied: Int, capacity: Int) = Canvas(Modifier.fillMaxWidth().height(42.dp).clearAndSetSemantics {}) {
    if (capacity <= 0) return@Canvas
    val dots = minOf(72, capacity)
    val rows = if (dots <= 6) 1 else if (dots <= 18) 2 else if (dots <= 42) 3 else 4
    val columns = (dots + rows - 1) / rows
    val filled = if (occupied >= capacity) dots else if (occupied == 0) 0 else (occupied.toFloat() / capacity * dots).roundToInt().coerceIn(1, dots - 1)
    val cell = Size(size.width / columns, size.height / rows)
    val radius = minOf(7.dp.toPx(), minOf(cell.width, cell.height) * 0.7f) / 2
    for (index in 0 until dots) {
        drawCircle(Color.White.copy(alpha = if (index < filled) 1f else 0.22f), radius, Offset((index % columns + 0.5f) * cell.width, (index / columns + 0.5f) * cell.height))
    }
}

/** The harvests of the cellar, or the day its newest bottle came in when none is known. */
@Composable
private fun VintageTile(inventory: DashboardCellar.Inventory, householdYears: List<Int>, selection: String?) {
    val vintages = inventory.vintages
    var picked by remember(selection) { mutableStateOf<Int?>(null) }
    val year = picked?.takeIf { it in vintages }
    val added = inventory.lastAddedAt.takeIf { vintages.isEmpty() }?.day
    Column(Modifier.background(homeTile, tileShape).heightIn(min = 119.dp).padding(14.dp), Arrangement.SpaceBetween) {
        TileTitle(if (year != null) L("%lld bouteilles de %@", vintages[year], year.toString()) else if (added != null) L("Dernier ajout") else L("Millésimes"))
        val peak = vintages.values.maxOrNull() ?: 0
        if (peak > 0) return@Column Chart(vintages, chartYears(vintages, householdYears), peak, year ?: vintages.filterValues { it == peak }.keys.min()) { picked = it }
        if (added == null) return@Column Text(L("Aucun millésime"), Modifier.padding(top = 8.dp).weight(1f, fill = false), style = Vinarium.type.subheadline, color = secondaryInk)
        Column(Modifier.clearAndSetSemantics { contentDescription = added.spokenDay }) {
            Text(added.compact("dMMM"), fontSize = 28.sp, lineHeight = 34.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-1).sp, color = vintageAccent, maxLines = 1)
            Text("${added.year}", style = Vinarium.type.subheadline, color = secondaryInk)
        }
    }
}

/** A common short axis makes the cellars directly comparable; widely separated harvests keep their own years. */
private fun chartYears(vintages: Map<Int, Int>, householdYears: List<Int>): List<Int> {
    val known = vintages.keys.sorted()
    return listOf(householdYears, known).firstOrNull { it.isNotEmpty() && it.last() - it.first() < 9 }?.let { (it.first()..it.last()).toList() } ?: known
}

/** Nine years at most to a tile, the rest scrolled to. */
@Composable
private fun Chart(vintages: Map<Int, Int>, years: List<Int>, peak: Int, selected: Int, onPick: (Int) -> Unit) {
    val scroll = rememberScrollState()
    val index = years.indexOf(selected)
    var room by remember { mutableIntStateOf(0) }
    LaunchedEffect(years, room) { if (years.size > 9 && room > 0) scroll.scrollTo((index + 0.5f).times(room / 9f).minus(room / 2f).roundToInt()) }
    Row(Modifier.fillMaxWidth().onSizeChanged { room = it.width }.then(if (years.size > 9) Modifier.horizontalScroll(scroll) else Modifier), verticalAlignment = Alignment.Bottom) {
        for (year in years) Bar(
            year, vintages[year] ?: 0, peak, year == selected,
            if (years.size > 9) Modifier.width(with(LocalDensity.current) { (room / 9f).toDp() }) else Modifier.weight(1f),
        ) { onPick(year) }
    }
}

@Composable
private fun Bar(year: Int, count: Int, peak: Int, isActive: Boolean, modifier: Modifier, onPick: () -> Unit) {
    val spoken = "$year · " + if (count == 1) L("1 bouteille") else L("%lld bouteilles", count)
    val ink = if (isActive) vintageAccent else secondaryInk
    Column(
        modifier.height(64.dp).plainClickable(count > 0, onClick = onPick).then(
            if (count == 0) Modifier.clearAndSetSemantics {} else Modifier.clearAndSetSemantics {
                contentDescription = spoken
                selected = isActive
                role = Role.Button
                onClick {
                    onPick()
                    true
                }
            },
        ),
        Arrangement.spacedBy(4.dp, Alignment.Bottom), Alignment.CenterHorizontally,
    ) {
        val fill = if (isActive) vintageAccent else if (Vinarium.colors.isDark) Color(0xFF714355) else Color(0xFFD9BDC7)
        Box(Modifier.size(11.dp, maxOf(2f, 46f * count / peak).dp).background(fill, RoundedCornerShape(2.dp)))
        Text(
            "%02d".format(year % 100), fontSize = 10.5.sp, lineHeight = 13.sp, fontWeight = if (isActive) FontWeight.SemiBold else FontWeight.Normal, maxLines = 1, softWrap = false,
            color = if (count == 0) ink.copy(alpha = 0.4f) else ink, style = TextStyle(fontFeatureSettings = "tnum"),
        )
    }
}

@Preview(showBackground = true)
@Composable
private fun HomeCellarSectionPreview() = PreviewSurface { HomeCellarSection(DashboardFixtures.cellars, onConfigure = {}) {} }
