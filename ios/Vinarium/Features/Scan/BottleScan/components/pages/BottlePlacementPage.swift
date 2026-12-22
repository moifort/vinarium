import SwiftUI

/// One bottle of a batch to place: where it stands in the batch, the wine,
/// the suggested slot as one big button, then every free slot as a tap that
/// places at once. "Plus tard" keeps the bottle out of the cellar.
struct BottlePlacementPage: View {
    let progress: CellarPlacementPage.Progress
    let wineName: String
    var beverageType: BeverageType = .wine
    let wineColor: WineColor?
    let wineVintage: Int?
    let groups: [CellarPlacementPage.Group]
    let suggestedPosition: String?
    let isPlacing: Bool
    /// The name of the cellar shown when it keeps no slots: one button, no slot.
    var openCellar: String? = nil
    var cellars: [CellarSummary] = []
    var selectedCellarId: Binding<String?> = .constant(nil)
    var onCancel: () -> Void = {}
    let onLater: () -> Void
    var onPlaceInOpenCellar: () -> Void = {}
    let onPlace: (_ position: String) -> Void

    /// The suggestion when there is one, else the first free slot.
    private var proposed: String? {
        suggestedPosition ?? groups.first?.positions.first?.label
    }

    private let columns = [GridItem(.adaptive(minimum: 64), spacing: 8)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ProgressView(value: Double(progress.bottle - 1), total: Double(max(progress.bottles, 1)))
                    .accessibilityHidden(true)

                wineCard

                if cellars.count > 1 {
                    CellarSwitcher(cellars: cellars, selection: selectedCellarId)
                        .disabled(isPlacing)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Où la ranger ?")
                        .font(.title2.bold())
                    Text(openCellar == nil
                        ? "Un toucher enregistre la place. « Plus tard » garde cette bouteille hors cave."
                        : "« Plus tard » garde cette bouteille hors cave.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let openCellar {
                    OpenCellarButton(cellarName: openCellar, isWorking: isPlacing, onTap: onPlaceInOpenCellar)
                } else if let proposed {
                    Button { onPlace(proposed) } label: {
                        Text("Placer en \(proposed)")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isPlacing)
                    .accessibilityIdentifier("placement-proposed")
                } else {
                    EmptyFullCellar()
                }

                ForEach(openCellar == nil ? groups : []) { group in
                    let others = group.positions.filter { $0.label != proposed }
                    if !others.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Rangée \(group.row)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(others) { position in
                                    Button { onPlace(position.label) } label: {
                                        Text(position.label)
                                            .font(.body.monospaced().weight(.semibold))
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
                                            .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(isPlacing)
                                    .accessibilityLabel("Placer en \(position.label)")
                                    .accessibilityIdentifier(position.label)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .navigationTitle("Bouteille \(progress.bottle) sur \(progress.bottles)")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if isPlacing, openCellar == nil {
                ZStack {
                    Color.black.opacity(0.1).ignoresSafeArea()
                    ProgressView()
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton(title: "Annuler", systemImage: "xmark", role: .cancel) { onCancel() }
                    .disabled(isPlacing)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Plus tard") { onLater() }
                    .disabled(isPlacing)
                    .accessibilityIdentifier("placement-later")
            }
        }
    }

    private var wineCard: some View {
        HStack(alignment: .top, spacing: 12) {
            BeverageBadge(beverageType: beverageType, color: wineColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(wineName)
                    .font(.headline)
                Text(cardDetails)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 18))
    }

    /// The vintage, and which bottle of this wine when there are several.
    private var cardDetails: String {
        let ofWine = String(localized: "\(progress.ofWine) sur \(progress.wineBottles)")
        guard let wineVintage else { return ofWine }
        return "\(wineVintage) · \(ofWine)"
    }
}

/// No free slot left in this cellar: the bottle can still wait outside.
private struct EmptyFullCellar: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "square.grid.3x3.fill")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("Aucune place libre dans cette cave.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 18))
    }
}

#Preview {
    NavigationStack {
        BottlePlacementPage(
            progress: .init(bottle: 2, bottles: 7, ofWine: 2, wineBottles: 3),
            wineName: "Les Pierrelles",
            wineColor: .red,
            wineVintage: 2020,
            groups: [
                .init(row: "A", positions: [.init(label: "A2"), .init(label: "A3"), .init(label: "A6")]),
                .init(row: "B", positions: [.init(label: "B1"), .init(label: "B5"), .init(label: "B7")]),
            ],
            suggestedPosition: "A2",
            isPlacing: false,
            onLater: {},
            onPlace: { _ in }
        )
    }
}

#Preview("Sans emplacement") {
    NavigationStack {
        BottlePlacementPage(
            progress: .init(bottle: 2, bottles: 3, ofWine: 1, wineBottles: 1),
            wineName: "Lagavulin 16 ans", beverageType: .spirit, wineColor: nil, wineVintage: nil,
            groups: [], suggestedPosition: nil, isPlacing: false, openCellar: "Placard",
            cellars: CellarSummary.withCupboard, selectedCellarId: .constant("placard"),
            onLater: {}, onPlace: { _ in }
        )
    }
}

#Preview("Full cellar") {
    NavigationStack {
        BottlePlacementPage(
            progress: .init(bottle: 1, bottles: 1, ofWine: 1, wineBottles: 1),
            wineName: "Brut Réserve",
            wineColor: .white,
            wineVintage: nil,
            groups: [],
            suggestedPosition: nil,
            isPlacing: false,
            onLater: {},
            onPlace: { _ in }
        )
    }
}
