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
                            FlowPositions(
                                positions: wine.positions,
                                outside: wine.bottles - wine.positions.count
                            )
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
        String(localized: "En cave · \(placed)   Hors cave · \(later)")
    }
}

/// Where each bottle of one wine went: its slot, or "Hors cave" in orange
/// for one waiting outside, wrapped on as many lines as they need.
private struct FlowPositions: View {
    let positions: [BottlePlace]
    let outside: Int

    var body: some View {
        WrappingRow(spacing: 6) {
            ForEach(Array(positions.enumerated()), id: \.offset) { _, position in
                PositionBadge(position: position)
            }
            ForEach(0 ..< outside, id: \.self) { _ in
                Text("Hors cave")
                    .font(.subheadline)
                    .lineLimit(1)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.systemGray5), in: .rect(cornerRadius: 6))
            }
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
