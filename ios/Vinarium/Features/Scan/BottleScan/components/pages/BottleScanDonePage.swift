import SwiftUI

/// The end of the flow: how many bottles went in, how many stand in a cellar and how
/// many wait outside, then where each wine's bottles are.
struct BottleScanDonePage: View {
    let wines: [PlacedWine]
    let onDone: () -> Void

    private static let heroHeight: CGFloat = 220

    private var total: Int { wines.reduce(0) { $0 + $1.bottles } }
    private var placed: Int { wines.reduce(0) { $0 + $1.placements.count } }

    private var scene: WineSheetPreview {
        (wines.first { $0.look.beverageType == .wine } ?? wines.first)?.look ?? .unknownDrink
    }

    /// The cellars are named once the bottles went to more than one.
    private var namesCellars: Bool {
        Set(wines.flatMap(\.placements).map(\.cellarName)).count > 1
    }

    var body: some View {
        BottleScanSheet(heroHeight: Self.heroHeight) {
            HeroLandscape(hero: .of(scene), height: Self.heroHeight)
                .overlay(alignment: .bottom) {
                    ScannedBottleStack(looks: wines.map(\.look), height: 117).padding(.bottom, 44)
                }
        } content: {
            VStack(spacing: 0) {
                BottleScanSheetTitle("\(total) bouteilles ajoutées")
                Text(verbatim: summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 7)
                VStack(spacing: 0) {
                    ForEach(wines) { wine in
                        PlacedWineRow(wine: wine, namesCellars: namesCellars)
                        if wine.id != wines.last?.id {
                            Divider().padding(.leading, PlacedWineRow.bottleColumn + 10)
                        }
                    }
                }
                .padding(.top, 11)
            }
        } dock: {
            BottleScanDock(title: "Terminé", id: "bottle-scan-done", action: onDone)
        }
        .navigationBarBackButtonHidden()
        .navigationTitle("\(total) bouteilles ajoutées")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) } }
    }

    private var summary: String {
        [
            placed > 0 ? String(localized: "\(placed) en cave") : nil,
            total > placed ? String(localized: "\(total - placed) hors cave") : nil,
        ].compactMap(\.self).joined(separator: " · ")
    }
}

/// One wine of the batch with where each of its bottles went.
private struct PlacedWineRow: View {
    let wine: PlacedWine
    let namesCellars: Bool

    static let bottleColumn: CGFloat = 49

    var body: some View {
        HStack(spacing: 10) {
            ScannedBottleView(look: wine.look, height: 70, maxWidth: 50)
                .frame(width: Self.bottleColumn)
            VStack(alignment: .leading, spacing: 3) {
                if let producer = wine.producer {
                    Text(verbatim: producer).font(.footnote).foregroundStyle(.secondary)
                }
                Text(verbatim: wine.look.name).font(.headline)
                ForEach(groups) { group in
                    WrappingRow(spacing: 5) {
                        if group.isCase {
                            HomeWinePosition(position: .cellar(group.name))
                            CaseTag(count: wine.cases, bottles: group.count)
                        } else if let count = group.openCount {
                            HomeWinePosition(position: .cellar(group.name))
                            if count > 1 { CellarCountTag(count: count) }
                        } else {
                            if namesCellars { CellarTag(name: group.name) }
                            ForEach(group.slots, id: \.self) { HomeWinePosition(position: .slot($0)) }
                        }
                    }
                    .padding(.top, 3)
                }
                if wine.outside > 0 {
                    HStack(spacing: 5) {
                        caption(Text("Hors cave"))
                        if wine.outside > 1 { CellarCountTag(count: wine.outside) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(wine.outside) hors cave")
                    .padding(.top, 3)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
        .frame(minHeight: 88)
        .accessibilityElement(children: .combine)
    }

    private func caption(_ text: Text) -> some View {
        text.font(.footnote).foregroundStyle(.secondary).frame(minHeight: 20)
    }

    private struct Group: Identifiable {
        struct ID: Hashable {
            let name: String
            let isCase: Bool
        }

        let id: ID
        let count: Int
        let slots: [String]

        var name: String { id.name }
        /// The bottles stand in their case, whole or what is left of it.
        var isCase: Bool { id.isCase }
        /// How many bottles, in a cellar without slots.
        var openCount: Int? { slots.isEmpty ? count : nil }
    }

    /// The places gathered by cellar, in the order the bottles went in; those left in
    /// their case apart.
    private var groups: [Group] {
        var ids: [Group.ID] = []
        var places: [Group.ID: [BottlePlace]] = [:]
        for placement in wine.placements {
            let id = Group.ID(name: placement.cellarName, isCase: placement.inCase)
            if places[id] == nil { ids.append(id) }
            places[id, default: []].append(placement.place)
        }
        return ids.map { id in
            let places = places[id] ?? []
            return Group(
                id: id, count: places.count,
                slots: places.compactMap { if case let .slot(slot) = $0 { slot } else { nil } }
            )
        }
    }
}

/// Lays its views out left to right at their own size, starting a new line
/// when the next one does not fit.
private struct WrappingRow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = frames(for: subviews, in: width)
        let maxX = frames.map(\.maxX).max() ?? 0
        let maxY = frames.map(\.maxY).max() ?? 0
        return CGSize(width: proposal.width ?? maxX, height: maxY)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(for: subviews, in: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func frames(for subviews: Subviews, in width: CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return frames
    }
}

#Preview("Rangement partiel") {
    NavigationStack { BottleScanDonePage(wines: PlacedWine.mixed, onDone: {}) }
}

#Preview("Caisses") {
    NavigationStack { BottleScanDonePage(wines: PlacedWine.withCases, onDone: {}) }
}

#Preview("Tout hors cave") {
    NavigationStack { BottleScanDonePage(wines: PlacedWine.outside, onDone: {}) }
}
