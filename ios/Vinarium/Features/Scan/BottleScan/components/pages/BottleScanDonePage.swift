import SwiftUI

/// The end of the flow: how many bottles went in, how many were placed and
/// how many wait out of the cellar, and where each wine now stands.
struct BottleScanDonePage: View {
    let wines: [PlacedWine]
    let placed: Int
    let later: Int
    let onDone: () -> Void

    private var total: Int { placed + later }

    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                    Text("\(total) bouteilles ajoutées")
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .listRowBackground(Color.clear)
            }

            Section {
                ForEach(wines) { wine in
                    HStack(alignment: .top, spacing: 12) {
                        BeverageBadge(beverageType: wine.beverageType, color: wine.color)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(wine.name)
                                .font(.headline)
                            if wine.positions.isEmpty {
                                Text("Hors cave")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            } else {
                                FlowPositions(positions: wine.positions)
                                if wine.positions.count < wine.bottles {
                                    Text("\(wine.bottles - wine.positions.count) hors cave")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                        Text(verbatim: "× \(wine.bottles)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: onDone) {
                Text("Terminé")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar)
            .accessibilityIdentifier("bottle-scan-done")
        }
        .navigationBarBackButtonHidden()
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summary: String {
        String(localized: "Rangées : \(placed), hors cave : \(later)")
    }
}

/// The slots of one wine, wrapped on as many lines as they need.
private struct FlowPositions: View {
    let positions: [String]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { badges }
            VStack(alignment: .leading, spacing: 6) { badges }
        }
    }

    private var badges: some View {
        ForEach(Array(positions.enumerated()), id: \.offset) { _, position in
            PositionBadge(position: position)
        }
    }
}

#Preview {
    NavigationStack {
        BottleScanDonePage(
            wines: [
                PlacedWine(id: "a", name: "Les Pierrelles", beverageType: .wine, color: .red, bottles: 3, positions: ["A1", "A2", "A3"]),
                PlacedWine(id: "b", name: "Clos des Mouches", beverageType: .wine, color: .white, bottles: 2, positions: ["B4"]),
                PlacedWine(id: "c", name: "Brut Réserve", beverageType: .wine, color: .white, bottles: 1, positions: []),
            ],
            placed: 4,
            later: 2,
            onDone: {}
        )
    }
}
