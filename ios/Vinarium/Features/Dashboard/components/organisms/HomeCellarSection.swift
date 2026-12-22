import SwiftUI

/// The filter belongs to the three tiles alone. The figures, carousel and lists
/// continue to describe the entire household.
struct HomeCellarSection: View {
    let cellars: [DashboardCellar]
    var onConfigure: (DashboardCellar.Setup) -> Void = { _ in }
    @Environment(\.dynamicTypeSize) private var typeSize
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
                DistributionTile(inventory: inventory)
                VStack(spacing: 10) {
                    if let setup = current?.pendingSetup {
                        ConfigureCellarTile { onConfigure(setup) }
                    } else {
                        CapacityTile(inventory: inventory, isOpen: current?.isOpen == true)
                    }
                    VintageTile(vintages: inventory.vintages, householdYears: household.vintages.keys.sorted())
                        .id(selected?.id)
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
            selectedID = id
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

private struct DistributionTile: View {
    let inventory: DashboardCellar.Inventory
    @ScaledMetric(relativeTo: .body) private var diameter: CGFloat = 114

    @ScaledMetric(relativeTo: .subheadline) private var legendSize: CGFloat = 14

    var body: some View {
        let total = inventory.bottleCount
        let size = min(230, max(114, diameter))
        VStack(alignment: .leading, spacing: 0) {
            Text("Répartition").font(.callout.weight(.semibold))
            Spacer(minLength: 8.5)
            ZStack {
                ring(total: total)
                VStack(spacing: 0) {
                    Text(total, format: .number)
                        .font(.title.weight(.semibold))
                        .tracking(-1)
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
            Spacer(minLength: 8.5)
            VStack(spacing: 4) {
                ForEach(inventory.legend, id: \.self) { group in
                    HStack(spacing: 7) {
                        Circle().fill(group.color).frame(width: 9, height: 9)
                        Text(group.label)
                        Spacer(minLength: 0)
                        Text(inventory.bottles[group, default: 0], format: .number)
                            .fontWeight(.semibold).monospacedDigit()
                    }
                    .font(.system(size: legendSize))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(14)
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.cellarTile, in: RoundedRectangle(cornerRadius: 19))
    }

    private func ring(total: Int) -> some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let width = size.width * 0.1
            if total == 0 {
                let rect = CGRect(origin: .zero, size: size).insetBy(dx: width / 2, dy: width / 2)
                context.stroke(Path(ellipseIn: rect), with: .color(.secondary.opacity(0.2)), lineWidth: width)
                return
            }
            var angle = -90.0
            for group in DashboardCellar.BottleGroup.allCases {
                let count = inventory.bottles[group, default: 0]
                guard count > 0 else { continue }
                let span = 360 * Double(count) / Double(total)
                let gap = count == total ? 0 : min(1.8, span / 4)
                var arc = Path()
                arc.addArc(center: center, radius: (size.width - width) / 2,
                           startAngle: .degrees(angle + gap), endAngle: .degrees(angle + span - gap),
                           clockwise: false)
                context.stroke(arc, with: .color(group.color), lineWidth: width)
                angle += span
            }
        }
        .accessibilityHidden(true)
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

    var body: some View {
        let figure = isOpen ? inventory.slotless : inventory.free
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(figure, format: .number)
                    .font(.title.weight(.bold)).tracking(-1)
                    .lineLimit(1).minimumScaleFactor(0.65)
                Text(caption(figure))
                    .font(.subheadline.weight(.medium)).tracking(-0.4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if isOpen {
                BottlePile(lit: .white.opacity(0.87), rest: .white.opacity(0.3))
            } else {
                rack
                Spacer(minLength: 5)
                Text(verbatim: "\(inventory.occupied.formatted())/\(inventory.capacity.formatted())")
                    .font(.footnote).opacity(0.87)
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel(occupancyLabel)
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
        .accessibilityIdentifier("cellar-capacity")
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

private struct VintageTile: View {
    let vintages: [Int: Int]
    let householdYears: [Int]
    @State private var picked: Int?

    var body: some View {
        let selection = picked.flatMap { year in
            vintages[year].map { (year: year, count: $0) }
        }
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let selection {
                    Text("\(selection.count) bouteilles de \(String(selection.year))")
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
            } else {
                Spacer(minLength: 8)
                Text("Aucun millésime")
                    .font(.subheadline)
                    .foregroundStyle(Color.cellarSecondary)
                Spacer(minLength: 8)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 119, maxHeight: .infinity, alignment: .leading)
        .background(Color.cellarTile, in: RoundedRectangle(cornerRadius: 19))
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
#Preview("One cellar") { HomeCellarSection(cellars: [DashboardCellar.samples[0]]) }
#if DEBUG
#Preview("Before setup") { HomeCellarSection(cellars: DashboardPage.Content.unconfiguredCellar.cellars) }
#Preview("Spirits and beers") { HomeCellarSection(cellars: DashboardPage.Content.withCupboard.cellars) }
#endif
#Preview("Large text") {
    ScrollView { HomeCellarSection(cellars: DashboardCellar.mixed) }
        .environment(\.dynamicTypeSize, .accessibility5)
}
