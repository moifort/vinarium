import SwiftUI

struct CellarPlacementPage: View {
    let wineName: String
    var beverageType: BeverageType = .wine
    let wineColor: WineColor?
    let wineVintage: Int?
    let groups: [Group]
    let suggestedPosition: String?
    let isPlacing: Bool
    /// The household's cellars; a switcher shows once there are two.
    var cellars: [CellarSummary] = []
    var selectedCellarId: Binding<String?> = .constant(nil)
    var onCancel: () -> Void = {}
    /// Set while several bottles are placed one after another: the header says
    /// which one, and a tap places it at once, the list being the confirmation.
    var progress: Progress? = nil
    /// Leaves this bottle out of the cellar and moves on to the next one.
    var onLater: (() -> Void)? = nil
    var onPlaceConfirmed: (_ position: String) -> Void

    @State private var positionToConfirm: String?

    var body: some View {
        VStack(spacing: 0) {
            if let progress {
                progressHeader(progress)
            }
            wineHeader
            if cellars.count > 1 {
                CellarSwitcher(cellars: cellars, selection: selectedCellarId)
                    .disabled(isPlacing)
                Divider()
            }

            List {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.positions) { pos in
                            Button {
                                if progress != nil {
                                    onPlaceConfirmed(pos.label)
                                } else {
                                    positionToConfirm = pos.label
                                }
                            } label: {
                                HStack {
                                    Text(pos.label)
                                        .font(.body.monospaced())
                                        .fontWeight(.medium)
                                    Spacer()
                                    if pos.label == suggestedPosition {
                                        Text("Suggéré")
                                            .font(.caption)
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(.blue)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                            .tint(.primary)
                            .disabled(isPlacing)
                            .accessibilityIdentifier(pos.label)
                        }
                    } header: {
                        Label("Rangée \(group.row)", systemImage: "cabinet")
                    }
                }
            }
            .alert(
                "Placer en \(positionToConfirm ?? "") ?",
                isPresented: Binding(
                    get: { positionToConfirm != nil },
                    set: { if !$0 { positionToConfirm = nil } }
                )
            ) {
                Button("Confirmer") {
                    if let position = positionToConfirm {
                        onPlaceConfirmed(position)
                    }
                }
                Button("Annuler", role: .cancel) {}
            }
        }
        .navigationTitle("Placement")
        .navigationBarTitleDisplayMode(.inline)
        // Scrim and spinner while the write runs; cancelling is disabled so the page
        // cannot close in the middle of the mutation.
        .overlay {
            if isPlacing {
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
            if let onLater {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Plus tard") { onLater() }
                        .disabled(isPlacing)
                        .accessibilityIdentifier("placement-later")
                }
            }
        }
    }

    private func progressHeader(_ progress: Progress) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Bouteille \(progress.bottle) sur \(progress.bottles)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            ProgressView(value: Double(progress.bottle), total: Double(max(progress.bottles, 1)))
                .accessibilityHidden(true)
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemGray6))
    }

    private var wineHeader: some View {
        HStack(spacing: 12) {
            BeverageBadge(beverageType: beverageType, color: wineColor)
            VStack(alignment: .leading) {
                Text(wineName)
                    .font(.headline)
                if let vintage = wineVintage {
                    Text(verbatim: "\(vintage)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let progress, progress.wineBottles > 1 {
                Text("\(progress.ofWine) sur \(progress.wineBottles)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(.systemGray5), in: .capsule)
            }
        }
        .padding()
        .background(Color(.systemGray6))
    }
}

extension CellarPlacementPage {
    /// Which bottle of a batch is being placed, and which of its own wine.
    struct Progress: Equatable {
        let bottle: Int
        let bottles: Int
        let ofWine: Int
        let wineBottles: Int
    }

    struct Group: Identifiable {
        let row: String
        let positions: [Position]
        var id: String { row }
    }

    struct Position: Identifiable {
        let label: String
        var id: String { label }
    }
}

#Preview {
    NavigationStack {
        CellarPlacementPage(
            wineName: "Château Margaux",
            wineColor: .red,
            wineVintage: 2018,
            groups: [
                .init(row: "A", positions: [.init(label: "A2"), .init(label: "A3"), .init(label: "A4")]),
                .init(row: "B", positions: [.init(label: "B1"), .init(label: "B5")]),
            ],
            suggestedPosition: "A3",
            isPlacing: false,
            onPlaceConfirmed: { _ in }
        )
    }
}

#Preview("Several bottles") {
    NavigationStack {
        CellarPlacementPage(
            wineName: "Les Pierrelles",
            wineColor: .red,
            wineVintage: 2020,
            groups: [
                .init(row: "A", positions: [.init(label: "A2"), .init(label: "A3")]),
                .init(row: "B", positions: [.init(label: "B1"), .init(label: "B5")]),
            ],
            suggestedPosition: "A2",
            isPlacing: false,
            progress: .init(bottle: 3, bottles: 8, ofWine: 2, wineBottles: 3),
            onLater: {},
            onPlaceConfirmed: { _ in }
        )
    }
}
