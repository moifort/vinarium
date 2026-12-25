import SwiftUI

/// A wine the cave's search found, or the free slot it asked for: the label close up, and
/// under it one line per cellar holding it, its slots above the cellar's name and the
/// cellar drawn small beside them. A large reserve is drawn across the card; its line
/// unfolds the card into the reserve's map.
struct CaveFoundCard: View {
    let found: Found
    let width: CGFloat
    /// A bottle just landed on one of its slots.
    var isLanded = false
    var onOpen: (String) -> Void = { _ in }
    var onUnfold: (String) -> Void = { _ in }
    var onTakeOut: (String) -> Void = { _ in }
    var onFill: (SlotTarget) -> Void = { _ in }

    struct Found: Identifiable, Equatable {
        let id: String
        let content: Content
        /// The cellars holding it, in the household's order.
        let lines: [Line]

        enum Content: Equatable {
            /// `bottleId` is the bottle the card opens, the first one along the cellars.
            case wine(CaveCuveeCard.Item, bottleId: String)
            case free(SlotTarget)
        }

        struct Line: Identifiable, Equatable {
            let stock: CellarStock
            /// The slots found there, in grid order.
            let slots: [CellarStock.Slot]
            /// How many bottles stand beside the slots, in wine cases.
            var cased = 0
            /// What the unfolded map shows; nil when the line does not unfold.
            var reserve: CaveReserveMap.Reserve?
            var id: String { stock.id }
        }

        /// The bottle's slot is "A2" as the server writes it.
        func holds(_ position: String, in cellarId: String) -> Bool {
            lines.contains { line in
                line.id == cellarId && line.slots.contains { "\($0.rowLabel)\($0.colLabel)" == position }
            }
        }
    }

    /// The picture is a little wider than tall.
    static func artHeight(width: CGFloat) -> CGFloat { (width / 1.18).rounded() }

    var body: some View {
        let height = Self.artHeight(width: width)
        VStack(spacing: 0) {
            switch found.content {
            case let .wine(item, bottleId):
                Button { onOpen(bottleId) } label: {
                    ZStack(alignment: .bottomLeading) {
                        CaveCardArt(artwork: item.artwork, style: item.style, size: CGSize(width: width, height: height))
                        CaveCardCaption(title: item.title, subtitle: item.subtitle, isFavorite: item.isFavorite)
                            .padding(.leading, 12)
                            .padding(.trailing, 10)
                            .padding(.bottom, 10)
                    }
                    .frame(width: width, height: height)
                    .clipped()
                    .overlay(alignment: .topTrailing) {
                        if let price = item.price {
                            PriceTag(content: .price(price), compact: true).padding([.top, .trailing], 11)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(verbatim: item.spokenText))
                .accessibilityIdentifier("cave-found-\(bottleId)")
                .contextMenu {
                    Button("Sortir de la cave", systemImage: "arrow.up.circle") { onTakeOut(bottleId) }
                }
            case let .free(target):
                CaveFreeSlotCard(
                    tag: "", spokenPosition: target.label, identifier: "cave-free-slot-\(target.position)",
                    size: CGSize(width: width, height: height), showsTag: false, cornerRadius: 0,
                    onTap: { onFill(target) }
                )
            }
            ForEach(Array(found.lines.enumerated()), id: \.element.id) { index, line in
                if index > 0 { Divider().padding(.horizontal, 12) }
                self.line(line)
            }
        }
        .frame(width: width)
        .background(Color(.secondarySystemBackground))
        .clipShape(.rect(cornerRadius: 16, style: .continuous))
        .overlay {
            if isLanded {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.tint, lineWidth: 2.5)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func line(_ line: Found.Line) -> some View {
        if case .zones = line.stock.plan {
            let content = VStack(alignment: .leading, spacing: 8) {
                text(line)
                CellarPlan(plan: line.stock.plan, size: .wide)
            }
            .padding(12)
            .contentShape(.rect)
            if line.reserve != nil {
                Button { onUnfold(line.id) } label: { content }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: spokenText(line)))
                    .accessibilityHint(Text("Déplier la réserve"))
                    .accessibilityIdentifier("cave-reserve-\(line.id)")
            } else {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: spokenText(line)))
            }
        } else {
            HStack(alignment: hasTags(line) ? .top : .center, spacing: 8) {
                text(line)
                CellarPlan(plan: line.stock.plan, size: .list)
            }
            .padding(12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spokenText(line)))
        }
    }

    private func hasTags(_ line: Found.Line) -> Bool { line.cased > 0 || !line.stock.positions.isEmpty }

    private func text(_ line: Found.Line) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if hasTags(line) { PositionStrip(positions: line.stock.positions, cased: line.cased) }
            Text(verbatim: line.stock.name)
                .font(.subheadline.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The bottles standing on no slot are counted aloud: nothing else says how many.
    private func spokenText(_ line: Found.Line) -> String {
        let loose = line.stock.count - line.slots.count
        return ([line.stock.name] + line.stock.positions + (loose > 0 ? [String(localized: "\(loose) bouteilles")] : []))
            .joined(separator: ", ")
    }
}

/// A wine's name over its picture, its heart beside it.
struct CaveCardCaption: View {
    let title: String
    let subtitle: String?
    let isFavorite: Bool
    /// Beside the bottle rather than under it, on the unfolded reserve.
    var isLarge = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(verbatim: title)
                    .font(isLarge ? .title3.weight(.semibold) : .subheadline.weight(.semibold))
                    .tracking(-0.4)
                    .lineLimit(isLarge ? 2 : 1)
                if isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .accessibilityLabel(Text("Favori"))
                }
            }
            if let subtitle {
                Text(verbatim: subtitle)
                    .font(isLarge ? .subheadline : .caption)
                    .tracking(-0.2)
                    .opacity(0.84)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .allowsTightening(true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension CaveCuveeCard.Item {
    var spokenText: String {
        [title, isFavorite ? String(localized: "Favori") : nil, subtitle, price]
            .compactMap(\.self)
            .joined(separator: ", ")
    }
}

#Preview("Plusieurs caves") {
    let results = CellarPage.Rails.build(
        cards: CaveCuveeCard.Item.previews, cellars: CellarSummary.previews, selectedCellarId: nil,
        freeOnly: false, knowsFreeSlots: true, search: CaveSearch(tags: [.drink(.red)])
    ).results ?? []
    ScrollView {
        HStack(alignment: .top, spacing: 13) {
            ForEach(results.prefix(2)) { CaveFoundCard(found: $0, width: 170) }
        }
        .padding(20)
    }
}
