import SwiftUI

/// The filter belongs to the three tiles alone. The figures, carousel and lists
/// continue to describe the entire household.
struct HomeCellarSection: View {
    let cellars: [DashboardCellar]
    var onConfigure: (DashboardCellar.Setup) -> Void = { _ in }
    var onCapacityTapped: (CaveOpening) -> Void = { _ in }
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedID: String?
    @ScaledMetric(relativeTo: .subheadline) private var pillSize: CGFloat = 14

    private var selected: DashboardCellar? {
        cellars.count > 1 ? cellars.first { $0.id == selectedID } : nil
    }

    var body: some View {
        let household = DashboardCellar.Inventory.combined(cellars)
        let current = cellars.count == 1 ? cellars.first : selected
        let inventory = current?.inventory ?? household
        VStack(spacing: 7) {
            if cellars.count > 1 {
                ScrollViewReader { reader in
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            pill(String(localized: "Toutes"), id: nil)
                            ForEach(cellars) { cellar in
                                pill(cellar.name ?? String(localized: "Cave principale"), id: cellar.id)
                            }
                        }
                    }
                    .contentMargins(.horizontal, 20, for: .scrollContent)
                    .scrollIndicators(.hidden)
                    .onChange(of: selectedID) {
                        withAnimation(.smooth(duration: 0.2)) { reader.scrollTo(selectedID) }
                    }
                }
            }

            let layout = typeSize >= .xxLarge
                ? AnyLayout(VStackLayout(spacing: 10))
                : AnyLayout(HStackLayout(spacing: 10))
            layout {
                DistributionTile(
                    inventory: inventory, selection: selected?.id,
                    // Every filter's legend takes its room, so none moves the ring.
                    legends: cellars.map(\.inventory.legend) + [household.legend]
                )
                VStack(spacing: 10) {
                    if let setup = current?.pendingSetup {
                        ConfigureCellarTile { onConfigure(setup) }
                            .transition(.opacity)
                    } else {
                        let isOpen = current?.isOpen == true
                        Button {
                            onCapacityTapped(DashboardCellar.caveOpening(selected: selected, inventory: inventory))
                        } label: {
                            CapacityTile(inventory: inventory, isOpen: isOpen)
                                .contentShape(.rect(cornerRadius: 19))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("cellar-capacity")
                        .transition(.opacity)
                    }
                    VintageTile(
                        vintages: inventory.vintages, householdYears: household.vintages.keys.sorted(),
                        lastAddedAt: inventory.lastAddedAt, selection: selected?.id
                    )
                }
                .frame(minWidth: 0, maxWidth: .infinity)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
        }
        .padding(.top, cellars.count > 1 ? 10 : 20)
        .onChange(of: cellars) {
            if selected == nil { selectedID = nil }
        }
    }

    private func pill(_ name: String, id: String?) -> some View {
        let active = selected?.id == id
        return Button {
            withAnimation(reduceMotion ? .easeInOut(duration: 0.18) : .timingCurve(0.33, 0, 0.2, 1, duration: 0.4)) {
                selectedID = id
            }
        } label: {
            Text(name)
                .font(.system(size: pillSize, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(active ? Color.white : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(active ? Color(light: 0x8B2442, dark: 0xA73451) : .cellarTile, in: Capsule())
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("cellar-filter-\(id ?? "all")")
        .id(id)
    }
}

private extension Color {
    static let cellarTile = Color(light: 0xF6F5F6, dark: 0x1C1C1E)
    static let cellarSecondary = Color(light: 0x706970, dark: 0xB4B2B7)
    static let vintageAccent = Color(light: 0x8B2442, dark: 0xF17B96)
}

private extension DashboardCellar.BottleGroup {
    var label: LocalizedStringKey {
        switch self {
        case .red: "Rouges"
        case .white: "Blancs"
        case .rosé: "Rosés"
        case .sparkling: "Bulles"
        case .unclassified: "Sans teinte"
        case .spirits: "Spiritueux"
        case .beers: "Bières"
        case .others: "Autres"
        }
    }

    var color: Color {
        switch self {
        case .red: Color(light: 0x8B1E3C, dark: 0xCB4766)
        case .white: Color(light: 0xD5A548, dark: 0xE6BB60)
        case .rosé: Color(light: 0xED9488, dark: 0xF5A298)
        case .sparkling: Color(light: 0x82ADBF, dark: 0x98C4DA)
        case .unclassified: .secondary
        case .spirits: Color(light: 0x7450AD, dark: 0xB69AEF)
        case .beers: Color(light: 0x168268, dark: 0x54C79B)
        case .others: Color(light: 0x7A5C48, dark: 0xB08968)
        }
    }
}

private extension DashboardCellar.LegendRow {
    var label: Text {
        switch slot {
        case .group(let group): Text(group.label)
        case .kind: Text(kind?.label ?? "")
        case .otherKinds: Text("Autres types")
        }
    }
}

private extension DashboardCellar.LegendRow.Slot {
    /// The first kind keeps its group's colour, the next ones are shades of it.
    var color: Color {
        switch self {
        case .group(let group), .kind(let group, rank: 0): group.color
        case .kind(.beers, rank: 1): Color(light: 0x7CC4AC, dark: 0x2B8466)
        case .kind(.beers, rank: 2): Color(light: 0x0C4F40, dark: 0xB2ECD3)
        case .kind(.beers, rank: 3): Color(light: 0x9DBB4E, dark: 0xB9D567)
        case .kind(.beers, _): Color(light: 0x4A9FA6, dark: 0x58B3C0)
        case .kind(_, rank: 1): Color(light: 0xB59BE0, dark: 0x7657BD)
        case .kind(_, rank: 2): Color(light: 0x45307A, dark: 0xE2D5FB)
        case .kind(_, rank: 3): Color(light: 0xC478BD, dark: 0xD987D0)
        case .kind: Color(light: 0x7F88D6, dark: 0x7F8BEE)
        case .otherKinds: Color(light: 0xA19BA8, dark: 0x77737D)
        }
    }
}

private struct DistributionTile: View {
    let inventory: DashboardCellar.Inventory
    let selection: String?
    let legends: [[DashboardCellar.LegendRow]]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var diameter: CGFloat = 114

    @ScaledMetric(relativeTo: .subheadline) private var legendSize: CGFloat = 14

    var body: some View {
        let total = inventory.bottleCount
        let size = min(230, max(114, diameter))
        VStack(alignment: .leading, spacing: 0) {
            Text("Répartition").font(.callout.weight(.semibold))
            ZStack {
                ring(total: total)
                    .id(reduceMotion ? selection : nil)
                    .transition(.opacity)
                VStack(spacing: 0) {
                    Text(total, format: .number)
                        .font(.title.weight(.semibold))
                        .tracking(-1)
                        .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(total)))
                    Text(total == 1 ? "bouteille" : "bouteilles")
                        .font(.caption)
                        .foregroundStyle(Color.cellarSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .frame(width: size * 0.64)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("cellar-bottle-total")
            .padding(.vertical, 8.5)
            ZStack {
                ForEach(Array(Set(legends)), id: \.self) { legend($0).hidden() }
                legend(inventory.legend)
                    .id(selection)
                    .transition(.opacity)
            }
            .frame(maxHeight: .infinity)
        }
        .padding(14)
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.cellarTile, in: RoundedRectangle(cornerRadius: 19))
    }

    private func legend(_ rows: [DashboardCellar.LegendRow]) -> some View {
        VStack(spacing: 4) {
            ForEach(rows, id: \.slot) { row in
                HStack(spacing: 7) {
                    Circle().fill(row.slot.color).frame(width: 9, height: 9)
                    row.label
                    Spacer(minLength: 0)
                    Text(row.count, format: .number)
                        .fontWeight(.semibold).monospacedDigit()
                }
                .font(.system(size: legendSize))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// One arc per slot, empty ones included: a slot the next cellar lacks closes
    /// in place, and the others slide to their new share.
    private func ring(total: Int) -> some View {
        let slots = DashboardCellar.LegendRow.Slot.ring
        let counts = Dictionary(uniqueKeysWithValues: inventory.legend.map { ($0.slot.arc, $0.count) })
        let shares = slots.map { total == 0 ? 0 : 360 * Double(counts[$0, default: 0]) / Double(total) }
        return ZStack {
            RingArc(start: 0, span: 360).fill(.secondary.opacity(total == 0 ? 0.2 : 0))
            ForEach(slots.indices, id: \.self) { index in
                RingArc(start: shares[..<index].reduce(0, +), span: shares[index]).fill(slots[index].color)
            }
        }
        .accessibilityHidden(true)
    }
}

/// An arc of the ring, in degrees from the top, with a thin gap at each end that closes
/// on a full circle.
private struct RingArc: Shape {
    var start: Double
    var span: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(start, span) }
        set { (start, span) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        guard span > 0.01 else { return Path() }
        let width = rect.width * 0.1
        let gap = max(0, min(1.8, span / 4, (360 - span) / 4))
        var arc = Path()
        arc.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: (rect.width - width) / 2,
                   startAngle: .degrees(start - 90 + gap), endAngle: .degrees(start - 90 + span - gap),
                   clockwise: false)
        return arc.strokedPath(StrokeStyle(lineWidth: width))
    }
}

private struct ConfigureCellarTile: View {
    let onTap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let surface = Color(light: 0xF5E9EE, dark: 0x38252F)
        let accent = Color(light: 0x8B2442, dark: 0xF0B4C6)
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "square.grid.3x3.fill")
                        .font(.system(size: 30))
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .background(surface, in: Circle().inset(by: -1.5))
                                .offset(x: 6, y: 6)
                        }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.75)
                }
                .foregroundStyle(accent)
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                Text("Configurer une cave")
                    .font(.callout.weight(.semibold))
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 133, maxHeight: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 19).fill(surface)
                    .overlay {
                        RoundedRectangle(cornerRadius: 19).fill(EllipticalGradient(
                            colors: [Color(hex: 0x9F6077).opacity(0.21), .clear],
                            center: UnitPoint(x: 0.02, y: 0.02), endRadiusFraction: 0.9
                        ))
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cellar-configure")
    }
}

private struct CapacityTile: View {
    let inventory: DashboardCellar.Inventory
    /// A cellar without slots: how many bottles it holds, no slot to count.
    var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let figure = isOpen ? inventory.slotless : inventory.free
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(figure, format: .number)
                    .font(.title.weight(.bold)).tracking(-1)
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(figure)))
                Text(caption(figure))
                    .font(.subheadline.weight(.medium)).tracking(-0.4)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            Spacer(minLength: 4)
            ZStack(alignment: .bottomLeading) {
                Group {
                    if isOpen {
                        BottlePile(lit: .white.opacity(0.87), rest: .white.opacity(0.3))
                    } else {
                        VStack(spacing: 5) {
                            rack
                            Text(verbatim: "\(inventory.occupied.formatted())/\(inventory.capacity.formatted())")
                                .font(.footnote).opacity(0.87)
                                .lineLimit(1).minimumScaleFactor(0.65)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .accessibilityLabel(occupancyLabel)
                        }
                    }
                }
                // The dots only fade when they change.
                .id([inventory.occupied, inventory.capacity])
                .transition(.opacity)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 133, maxHeight: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 19)
                .fill(Color(light: 0x8B2442, dark: 0x641C35))
                .overlay {
                    RoundedRectangle(cornerRadius: 19).fill(EllipticalGradient(
                        colors: [Color(hex: 0xFA8798).opacity(0.29), .clear],
                        center: UnitPoint(x: 0.92, y: -0.26), endRadiusFraction: 0.8
                    ))
                }
        }
        .accessibilityElement(children: .combine)
    }

    private func caption(_ figure: Int) -> LocalizedStringKey {
        if isOpen { return figure == 1 ? "bouteille" : "bouteilles" }
        return figure == 1 ? "place libre" : "places libres"
    }

    private var occupancyLabel: Text {
        inventory.occupied == 1
            ? Text("1 occupée sur \(inventory.capacity)")
            : Text("\(inventory.occupied) occupées sur \(inventory.capacity)")
    }

    /// One dot per slot while legible. Larger cellars use a bounded, proportional
    /// sample, keeping the final free slot and the first occupied slot visible.
    private var rack: some View {
        Canvas { context, size in
            let capacity = inventory.capacity
            guard capacity > 0 else { return }
            let dots = min(72, capacity)
            let rows = dots <= 6 ? 1 : dots <= 18 ? 2 : dots <= 42 ? 3 : 4
            let columns = (dots + rows - 1) / rows
            let fraction = Double(inventory.occupied) / Double(capacity)
            let filled = inventory.free == 0 ? dots : inventory.occupied == 0 ? 0
                : min(dots - 1, max(1, Int((fraction * Double(dots)).rounded())))
            let cellWidth = size.width / CGFloat(columns)
            let cellHeight = size.height / CGFloat(rows)
            let diameter = min(7, min(cellWidth, cellHeight) * 0.7)
            for index in 0..<dots {
                let rect = CGRect(x: (CGFloat(index % columns) + 0.5) * cellWidth - diameter / 2,
                                  y: (CGFloat(index / columns) + 0.5) * cellHeight - diameter / 2,
                                  width: diameter, height: diameter)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(index < filled ? 1 : 0.22)))
            }
        }
        .frame(height: 42)
        .accessibilityHidden(true)
    }
}

/// The harvests of the cellar, or the day its newest bottle came in when none is known.
private struct VintageTile: View {
    let vintages: [Int: Int]
    let householdYears: [Int]
    let lastAddedAt: Date?
    let selection: String?
    @State private var picked: Int?

    var body: some View {
        ZStack(alignment: .leading) {
            // Two cellars with the same harvests share their bars: nothing fades.
            content
                .id(Contents(vintages: vintages, years: chartYears, lastAddedAt: vintages.isEmpty ? lastAddedAt : nil))
                .transition(.opacity)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 119, maxHeight: .infinity, alignment: .leading)
        .background(Color.cellarTile, in: RoundedRectangle(cornerRadius: 19))
        .onChange(of: selection) { picked = nil }
    }

    private struct Contents: Hashable {
        let vintages: [Int: Int]
        let years: [Int]
        let lastAddedAt: Date?
    }

    private var content: some View {
        let selection = picked.flatMap { year in
            vintages[year].map { (year: year, count: $0) }
        }
        return VStack(alignment: .leading, spacing: 0) {
            Group {
                if let selection {
                    Text("\(selection.count) bouteilles de \(String(selection.year))")
                } else if vintages.isEmpty, lastAddedAt != nil {
                    Text("Dernier ajout")
                } else {
                    Text("Millésimes")
                }
            }
            .font(.callout.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .accessibilityIdentifier("cellar-vintage-title")
            if let peak = vintages.values.max(), peak > 0,
               let firstPeak = vintages.filter({ $0.value == peak }).keys.min() {
                Spacer(minLength: 6)
                chart(peak: peak, selected: selection?.year ?? firstPeak)
            } else if let lastAddedAt {
                Spacer(minLength: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: lastAddedAt.compact(.dateTime.day().month(.abbreviated)))
                        .accessibilityLabel(Text(lastAddedAt, format: .dateTime.day().month(.wide)))
                        .font(.title.weight(.semibold)).tracking(-1)
                        .foregroundStyle(Color.vintageAccent)
                    Text(lastAddedAt, format: .dateTime.year())
                        .font(.subheadline)
                        .foregroundStyle(Color.cellarSecondary)
                }
                .lineLimit(1).minimumScaleFactor(0.65)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("cellar-last-added")
            } else {
                Spacer(minLength: 8)
                Text("Aucun millésime")
                    .font(.subheadline)
                    .foregroundStyle(Color.cellarSecondary)
                Spacer(minLength: 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // A common short axis makes the cellars directly comparable.
    private var chartYears: [Int] {
        if let first = householdYears.first, let last = householdYears.last, last - first < 9 {
            return Array(first...last)
        }
        let known = vintages.keys.sorted()
        if let first = known.first, let last = known.last, last - first < 9 {
            return Array(first...last)
        }
        return known
    }

    /// Show gaps on a short timeline. For widely separated harvests keep the
    /// actual years and scroll through them without allocating all intervening years.
    @ViewBuilder
    private func chart(peak: Int, selected: Int) -> some View {
        let years = chartYears
        if years.count > 9 {
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(years, id: \.self) { year in
                            bar(year, peak: peak, selected: selected)
                                .containerRelativeFrame(.horizontal, count: 9, spacing: 0)
                                .id(year)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onAppear { reader.scrollTo(selected, anchor: .center) }
            }
        } else {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(years, id: \.self) { year in
                    bar(year, peak: peak, selected: selected)
                }
            }
        }
    }

    private func bar(_ year: Int, peak: Int, selected: Int) -> some View {
        let count = vintages[year, default: 0]
        let active = year == selected
        return Button {
            picked = year
        } label: {
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(active ? Color.vintageAccent : Color(light: 0xD9BDC7, dark: 0x714355))
                    .frame(width: 11, height: max(2, 46 * CGFloat(count) / CGFloat(peak)))
                Text(verbatim: String(format: "%02d", year % 100))
                    .font(.system(size: 10.5, weight: active ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(active ? Color.vintageAccent : Color.cellarSecondary)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .bottom)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(count == 0)
        .accessibilityHidden(count == 0)
        .accessibilityLabel(caption(year, count: count))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("cellar-vintage-\(year)")
    }

    private func caption(_ year: Int, count: Int) -> Text {
        let date = Text(verbatim: String(year)).fontWeight(.semibold).foregroundStyle(Color.vintageAccent)
        let bottles = count == 1 ? Text("1 bouteille") : Text("\(count) bouteilles")
        return Text("\(date) · \(bottles)")
    }
}

#Preview("Household") { HomeCellarSection(cellars: DashboardCellar.samples) }
#Preview("Spirits") { HomeCellarSection(cellars: [DashboardCellar.withSpirits[1]]) }
#Preview("One cellar") { HomeCellarSection(cellars: [DashboardCellar.samples[0]]) }
#if DEBUG
#Preview("Before setup") { HomeCellarSection(cellars: DashboardPage.Content.unconfiguredCellar.cellars) }
#Preview("Spirits and beers") { HomeCellarSection(cellars: DashboardPage.Content.withCupboard.cellars) }
#endif
#Preview("Large text") {
    ScrollView { HomeCellarSection(cellars: DashboardCellar.mixed) }
        .environment(\.dynamicTypeSize, .accessibility5)
}
