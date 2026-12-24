import SwiftUI

/// What the photo showed, before anything is written: the labels nobody could read
/// gathered at the top, then one line per wine or drink, counted, corrected by a tap,
/// dropped by a swipe. The button adds every bottle kept.
struct BottleChecklistPage: View {
    enum Action {
        case count(Int, Int)
        /// Drops a line, or takes it back.
        case toggle(Int)
        case correct(Int)
        case add
        case retake
        case close
    }

    let wines: [DetectedWine]
    let kept: Set<Int>
    var maxBottles = 60
    let onAction: (Action) -> Void

    private static let heroHeight: CGFloat = 163

    private var readable: [DetectedWine] { wines.filter(\.isNamed) }
    private var unreadable: [DetectedWine] { wines.filter { !$0.isNamed } }
    private var keptWines: [DetectedWine] { readable.filter { kept.contains($0.id) } }
    /// The bottles kept whose number is known.
    private var keptBottles: Int { keptWines.filter { !$0.needsCount }.reduce(0) { $0 + $1.count } }
    private var needsCount: Bool { keptWines.contains(where: \.needsCount) }

    /// The landscape follows what is kept: a wine's vineyard first, else the drink's own.
    private var scene: WineSheetPreview {
        let wine = keptWines.first { $0.label.beverageType == .wine } ?? keptWines.first
        return wine?.look ?? .unknownDrink
    }

    var body: some View {
        List {
            header
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            ForEach(readable) { wine in
                row(wine)
            }
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .ignoresSafeArea(edges: .top)
        .modifier(ClearBarOverHero(heroHeight: Self.heroHeight))
        .scrollEdgeEffectHidden(true, for: .bottom)
        .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        .animation(.smooth(duration: 0.25), value: kept)
        // Read by VoiceOver; on screen the sheet carries the title.
        .navigationTitle("Vérifier les bouteilles")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
            ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) { onAction(.close) }
            }
            ToolbarItem(placement: .primaryAction) {
                ToolbarIconButton(title: "Reprendre la photo", systemImage: "camera") { onAction(.retake) }
                    .accessibilityIdentifier("bottle-scan-retake")
            }
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            HeroLandscape(hero: .of(scene), height: Self.heroHeight)
            VStack(spacing: 14) {
                VStack(spacing: 6) {
                    BottleScanSheetTitle("Vérifier les bouteilles")
                    Text(verbatim: wines.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("bottle-scan-summary")
                }
                if let first = unreadable.first { unreadableCard(first) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 6)
            .background(Color(.systemBackground), in: .scanSheet)
            .padding(.top, -BottleScanSheetTitle.overlap)
        }
    }

    private func unreadableCard(_ first: DetectedWine) -> some View {
        Button { onAction(.correct(first.id)) } label: {
            HStack(spacing: 11) {
                Image(systemName: "text.viewfinder")
                    .font(.title3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Group {
                        if unreadable.allSatisfy({ $0.cases > 0 }) {
                            Text("\(unreadable.reduce(0) { $0 + $1.cases }) caisses illisibles")
                        } else {
                            Text("\(unreadable.count) étiquettes illisibles")
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    Text(readable.isEmpty ? "Identifier une bouteille" : "Identifier ou laisser de côté")
                        .font(.footnote)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.scanWarning)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.scanWarningGround, in: .rect(cornerRadius: 17))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("bottle-scan-unreadable")
    }

    private func row(_ wine: DetectedWine) -> some View {
        let isKept = kept.contains(wine.id)
        // A line between two rows only: hiding one edge hides the line it shares.
        var hidden: VerticalEdge.Set = []
        if wine.id == readable.first?.id { hidden.insert(.top) }
        if wine.id == readable.last?.id { hidden.insert(.bottom) }
        return BottleChecklistRow(
            item: .init(
                look: wine.look, producer: wine.producer, name: wine.label.name, details: wine.details,
                inCellar: wine.inCellar, isKept: isKept, count: wine.count,
                cases: wine.cases, needsCount: wine.needsCount
            ),
            maxCount: maxBottles,
            onCount: { onAction(.count(wine.id, $0)) },
            onRestore: { onAction(.toggle(wine.id)) },
            onCorrect: { onAction(.correct(wine.id)) }
        )
        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
        .listRowSeparator(.hidden, edges: hidden)
        .alignmentGuide(.listRowSeparatorLeading) { _ in BottleChecklistRow.bottleColumn + 10 }
        .swipeActions(edge: .trailing) {
            if isKept {
                // Without the destructive role, which takes the row away: it stays, faded.
                Button("Écarter") { onAction(.toggle(wine.id)) }
                    .tint(.red)
            }
        }
        .accessibilityIdentifier("bottle-row-\(wine.id)")
    }

    private var dock: some View {
        let extra = keptBottles - maxBottles
        let warning: LocalizedStringKey? = if needsCount {
            "Indiquez le nombre de bouteilles de la caisse"
        } else if extra > 0 {
            "\(maxBottles) bouteilles au plus par ajout : \(extra) à retirer"
        } else {
            nil
        }
        let title: LocalizedStringKey = if keptBottles > 0 {
            "Ajouter \(keptBottles) bouteilles"
        } else if needsCount {
            "Ajouter les bouteilles"
        } else {
            "Aucune bouteille sélectionnée"
        }
        return BottleScanDock(
            warning: warning,
            title: title,
            id: "bottle-scan-add",
            isEnabled: keptBottles > 0 && extra <= 0 && !needsCount
        ) { onAction(.add) }
    }
}

#Preview("Mixte") {
    NavigationStack {
        BottleChecklistPage(wines: DetectedWine.mixed, kept: [0, 1, 2, 3, 4], onAction: { _ in })
    }
}

#Preview("Caisses") {
    NavigationStack {
        BottleChecklistPage(wines: DetectedWine.withCases, kept: [0, 1, 2, 3], onAction: { _ in })
    }
}

#Preview("Illisibles") {
    NavigationStack {
        BottleChecklistPage(wines: DetectedWine.shelf, kept: [0, 1, 3], onAction: { _ in })
    }
}

#Preview("Toutes illisibles") {
    NavigationStack {
        BottleChecklistPage(wines: DetectedWine.unreadable, kept: [], onAction: { _ in })
    }
}
