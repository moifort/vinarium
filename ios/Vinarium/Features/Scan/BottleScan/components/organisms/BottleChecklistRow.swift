import SwiftUI
import UIKit

/// One readable wine of the checklist: a tick on the left, the wine in the
/// middle (a tap corrects it), how many bottles on the right.
struct BottleChecklistRow: View {
    struct Item {
        let thumbnail: UIImage?
        let beverageType: BeverageType
        let color: WineColor?
        let name: String
        let details: String?
        let inCellar: Int
        let isKept: Bool
        let count: Int
    }

    let item: Item
    var maxCount = 24
    let onToggle: () -> Void
    let onCount: (Int) -> Void
    let onCorrect: () -> Void

    @ScaledMetric(relativeTo: .body) private var thumbWidth: CGFloat = 26
    @ScaledMetric(relativeTo: .body) private var thumbHeight: CGFloat = 44

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: item.isKept ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isKept ? Color.accentColor : Color.secondary)
                    .frame(minWidth: 32, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isKept ? "Gardé" : "Écarté")

            Button(action: onCorrect) {
                HStack(spacing: 10) {
                    if let thumbnail = item.thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                            .frame(width: thumbWidth, height: thumbHeight)
                            .clipShape(.rect(cornerRadius: 4))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            BeverageBadge(beverageType: item.beverageType, color: item.color)
                            Text(item.name)
                                .font(.headline)
                                .fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        if let details = item.details {
                            Text(details)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        if item.inCellar > 0 {
                            Text("\(item.inCellar) déjà en cave")
                                .font(.subheadline)
                                .foregroundStyle(.orange)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .opacity(item.isKept ? 1 : 0.55)
            .accessibilityHint("Corriger")

            BottleCountControl(count: item.count, maxCount: maxCount, onCount: onCount)
        }
        .padding(.vertical, 2)
    }
}

/// How many bottles of one wine: the number between its minus and plus.
private struct BottleCountControl: View {
    let count: Int
    let maxCount: Int
    let onCount: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button { onCount(count - 1) } label: {
                Image(systemName: "minus")
                    .frame(width: 36, height: 36)
                    .contentShape(.rect)
            }
            .disabled(count <= 1)
            .accessibilityLabel("Retirer une bouteille")
            Text(verbatim: "\(count)")
                .font(.body.weight(.semibold).monospacedDigit())
                .frame(minWidth: 18)
            Button { onCount(count + 1) } label: {
                Image(systemName: "plus")
                    .frame(width: 36, height: 36)
                    .contentShape(.rect)
            }
            .disabled(count >= maxCount)
            .accessibilityLabel("Ajouter une bouteille")
        }
        .buttonStyle(.plain)
        .font(.body.weight(.semibold))
        .background(Color(.tertiarySystemFill), in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bouteilles")
        .accessibilityValue(Text(verbatim: "\(count)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if count < maxCount { onCount(count + 1) }
            case .decrement: if count > 1 { onCount(count - 1) }
            @unknown default: break
            }
        }
    }
}

#Preview {
    List {
        BottleChecklistRow(
            item: .init(
                thumbnail: nil, beverageType: .wine, color: .red, name: "Les Pierrelles",
                details: "Domaine Belle · 2020", inCellar: 2, isKept: true, count: 3
            ),
            onToggle: {}, onCount: { _ in }, onCorrect: {}
        )
        BottleChecklistRow(
            item: .init(
                thumbnail: nil, beverageType: .wine, color: .white, name: "Clos des Mouches",
                details: "Joseph Drouhin · 2019", inCellar: 0, isKept: false, count: 2
            ),
            onToggle: {}, onCount: { _ in }, onCorrect: {}
        )
    }
}
