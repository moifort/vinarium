import SwiftUI

/// One bottle of the batch to place: the bottle in its landscape, the cellar with its
/// free slots, the first one already chosen. "Plus tard" keeps it out of the cellar.
/// A wine case is one step: it goes whole beside the slots, or its bottles take some.
struct BottlePlacementPage: View {
    enum Action {
        case select(String)
        case cellar(String?)
        case unpack
        case repack
        case place
        case later
        case back
        case retry
        case finish
    }

    /// The cellar shown.
    enum Cellar {
        case loading
        /// It could not be read.
        case failed
        case slots([[String]], free: Set<String>, selected: String?)
        case open(name: String)
    }

    /// How the bottle stands to the wine case it came in.
    enum Packing: Equatable {
        case loose
        /// The bottle stands for its case, set down as it is.
        case whole(canUnpack: Bool)
        /// The case is emptied, bottle after bottle.
        case unpacked
    }

    let bottle: BottleToPlace
    let number: Int
    /// The bottles placed at once: more than one for a case.
    var count = 1
    let total: Int
    let cellar: Cellar
    var packing = Packing.loose
    var cellars: [CellarSummary] = []
    /// Nil for the primary cellar.
    var cellarId: String? = nil
    /// The bottle already stands in a cellar: the reader came back to it.
    var isPlaced = false
    var canGoBack = false
    var isPlacing = false
    let onAction: (Action) -> Void

    private static let heroHeight: CGFloat = 246

    private var shownCellar: CellarSummary? {
        cellars.first { $0.id == cellarId } ?? cellars.first(where: \.isPrimary)
    }

    private var isWhole: Bool { if case .whole = packing { true } else { false } }

    private var progress: LocalizedStringKey {
        if count == 1 { return "Bouteille \(number) sur \(total)" }
        return count == total ? "\(count) bouteilles" : "Bouteilles \(number) à \(number + count - 1) sur \(total)"
    }

    var body: some View {
        BottleScanSheet(heroHeight: Self.heroHeight) {
            WineHeroScene(hero: .of(bottle.look), height: Self.heroHeight, bottleHeight: 150, bottleTop: 56)
        } content: {
            VStack(spacing: 0) {
                Text(progress)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.wineInk)
                    .padding(.bottom, 5)
                BottleScanSheetTitle(verbatim: bottle.look.name)
                Text(verbatim: [bottle.producer, bottle.details].compactMap(\.self).joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 7)
                if cellars.count > 1 { cellarMenu.padding(.top, 17) }
                plan.padding(.top, 18)
            }
            .padding(.top, -4)
        } dock: { dock }
        .navigationTitle(Text(progress))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
            if canGoBack {
                ToolbarItem(placement: .topBarLeading) {
                    ToolbarIconButton(title: "Bouteille précédente", systemImage: "chevron.left") { onAction(.back) }
                        .accessibilityIdentifier("placement-back")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                ToolbarIconButton(title: "Terminer le rangement", systemImage: "xmark") { onAction(.finish) }
                    .accessibilityIdentifier("placement-finish")
            }
        }
    }

    private var cellarMenu: some View {
        Menu {
            Picker("Cave", selection: Binding(get: { shownCellar?.placementID }, set: { onAction(.cellar($0)) })) {
                ForEach(cellars) { cellar in
                    Label { Text(verbatim: cellar.displayName) } icon: { Image(symbol: cellar.symbol) }
                        .tag(cellar.placementID)
                }
            }
        } label: {
            HStack(spacing: 12) {
                if let shownCellar {
                    Image(symbol: shownCellar.symbol).foregroundStyle(Color.wineInk).accessibilityHidden(true)
                    Text(verbatim: shownCellar.displayName).font(.body.weight(.medium)).foregroundStyle(.primary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.wineInk)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 17))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!isPlacing)
        .accessibilityIdentifier("cellar-switcher")
    }

    @ViewBuilder
    private var plan: some View {
        switch cellar {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, minHeight: 180)
        case .failed:
            note("Cave indisponible", symbol: "cabinet", text: "Les places n'ont pas pu être lues.")
        case .open, .slots:
            if isWhole { wineCase } else { spot }
        }
    }

    /// The case set down as it is, whatever the cellar.
    private var wineCase: some View {
        let cellar = shownCellar?.displayName ?? ""
        let isOne = bottle.cases == 1
        return VStack(spacing: 0) {
            note(
                isOne ? "Caisse de \(count) bouteilles" : "\(bottle.cases) caisses, \(count) bouteilles",
                text: isOne
                    ? "Elle sera posée dans \(cellar), sans emplacement."
                    : "Elles seront posées dans \(cellar), sans emplacement."
            ) { WineCrateIcon().frame(width: 46, height: 46) }
            if packing == .whole(canUnpack: true) {
                packingButton("Choisir des places", id: "placement-unpack") { onAction(.unpack) }
                    .padding(.top, 4)
            }
        }
    }

    private var repackButton: some View {
        packingButton("Laisser en caisse", id: "placement-repack") { onAction(.repack) }
    }

    private func packingButton(
        _ title: LocalizedStringKey, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.wineInk)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!isPlacing)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private var spot: some View {
        switch cellar {
        case .loading, .failed:
            EmptyView()
        case let .open(name):
            note("Sans emplacement", symbol: "bottle.pile", text: "La bouteille sera rangée dans \(name).")
        case let .slots(_, free, _) where free.isEmpty:
            VStack(spacing: 0) {
                note(
                    "Cette cave est pleine", symbol: "cabinet.fill",
                    text: cellars.count > 1
                        ? "Une autre cave peut accueillir la bouteille, ou elle attendra hors cave."
                        : "La bouteille attendra hors cave."
                )
                // What is left of the case still stands there without a slot.
                if packing == .unpacked { repackButton.padding(.top, 4) }
            }
        case let .slots(slots, free, selected):
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("Places libres")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if packing == .unpacked { repackButton.padding(.vertical, -12) }
                }
                CellarSlotGrid(slots: slots, free: free, selected: selected) { onAction(.select($0)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func note(_ title: LocalizedStringKey, symbol: String, text: LocalizedStringKey) -> some View {
        note(title, text: text) { Image(symbol: symbol).font(.system(size: 40)) }
    }

    private func note(
        _ title: LocalizedStringKey, text: LocalizedStringKey, @ViewBuilder icon: () -> some View
    ) -> some View {
        VStack(spacing: 9) {
            icon()
                .foregroundStyle(Color.wineInk)
                .padding(.bottom, 5)
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text(text)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 300)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
    }

    @ViewBuilder
    private var dock: some View {
        let later = BottleScanDock.Link(
            title: isPlaced ? "Garder cette place" : "Plus tard", id: "placement-later"
        ) { onAction(.later) }
        switch cellar {
        case .loading:
            BottleScanDock(link: later)
        case .failed:
            BottleScanDock(title: "Réessayer", id: "placement-retry", link: later) { onAction(.retry) }
        case .open where isWhole, .slots where isWhole:
            BottleScanDock(
                title: bottle.cases == 1 ? "Ranger la caisse" : "Ranger les \(bottle.cases) caisses",
                id: "placement-case", isWorking: isPlacing, link: later
            ) { onAction(.place) }
        case let .open(name):
            BottleScanDock(
                title: "Ranger dans \(name)", id: "placement-open", isWorking: isPlacing, link: later
            ) { onAction(.place) }
        case let .slots(_, _, selected?):
            BottleScanDock(
                title: "Placer en \(selected.paddedSlot)", id: "placement-proposed", isWorking: isPlacing, link: later
            ) { onAction(.place) }
        case .slots:
            BottleScanDock(link: later)
        }
    }
}

#Preview("Places") {
    NavigationStack {
        BottlePlacementPage(
            bottle: .preview, number: 2, total: 7, cellar: .preview, cellars: CellarSummary.withCupboard,
            canGoBack: true, onAction: { _ in }
        )
    }
}

#Preview("Grande cave") {
    NavigationStack {
        BottlePlacementPage(bottle: .preview, number: 1, total: 7, cellar: .previewLarge, onAction: { _ in })
    }
}

#Preview("Sans emplacement") {
    NavigationStack {
        BottlePlacementPage(
            bottle: .preview, number: 2, total: 3, cellar: .open(name: "Placard"),
            cellars: CellarSummary.withCupboard, cellarId: "placard", onAction: { _ in }
        )
    }
}

#Preview("Caisse") {
    NavigationStack {
        BottlePlacementPage(
            bottle: .previewCase, number: 1, count: 6, total: 9, cellar: .preview,
            packing: .whole(canUnpack: true), cellars: CellarSummary.withCupboard, onAction: { _ in }
        )
    }
}

#Preview("Caisse ouverte") {
    NavigationStack {
        BottlePlacementPage(
            bottle: .previewCase, number: 1, total: 6, cellar: .preview, packing: .unpacked, onAction: { _ in }
        )
    }
}

#Preview("Pleine") {
    NavigationStack {
        BottlePlacementPage(
            bottle: .preview, number: 1, total: 1, cellar: .slots([["A1"]], free: [], selected: nil),
            onAction: { _ in }
        )
    }
}
