import SwiftUI
import UIKit

/// What the photo showed, before anything is written: unreadable labels
/// gathered at the top, then one line per wine, ticked, counted and
/// corrected by a tap. The button adds every bottle kept, then places them.
struct BottleChecklistPage: View {
    enum Action {
        case toggle(Int)
        case count(Int, Int)
        case correct(Int)
        case add
        case retake
        case close
    }

    let wines: [DetectedWine]
    let kept: Set<Int>
    let thumbnails: [Int: UIImage]
    var maxBottles = 24
    let onAction: (Action) -> Void

    private var readable: [DetectedWine] { wines.filter(\.isNamed) }
    private var unreadable: [DetectedWine] { wines.filter { !$0.isNamed } }

    private var keptBottles: Int {
        readable.filter { kept.contains($0.id) }.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        List {
            if let first = unreadable.first {
                Section {
                    Button { onAction(.correct(first.id)) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(unreadable.count) étiquettes illisibles")
                                    .font(.headline)
                                    .foregroundStyle(.orange)
                                Text("Identifier le vin ou continuer sans lui")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("bottle-scan-unreadable")
                }
            }

            Section {
                ForEach(readable) { wine in
                    BottleChecklistRow(
                        item: item(for: wine),
                        maxCount: maxBottles,
                        onToggle: { onAction(.toggle(wine.id)) },
                        onCount: { onAction(.count(wine.id, $0)) },
                        onCorrect: { onAction(.correct(wine.id)) }
                    )
                    .accessibilityIdentifier("bottle-row-\(wine.id)")
                }
            } footer: {
                Text("Touchez un vin pour le corriger.")
            }
        }
        .safeAreaInset(edge: .bottom) { addBar }
        .navigationTitle("Vérifier les vins")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) { onAction(.close) }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Reprendre") { onAction(.retake) }
                    .accessibilityIdentifier("bottle-scan-retake")
            }
        }
    }

    private var addBar: some View {
        VStack(spacing: 6) {
            if keptBottles > maxBottles {
                Text("\(maxBottles) bouteilles au plus par ajout")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            Button {
                onAction(.add)
            } label: {
                Text("Ajouter \(keptBottles) bouteilles et ranger")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(keptBottles == 0 || keptBottles > maxBottles)
            .accessibilityIdentifier("bottle-scan-add")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func item(for wine: DetectedWine) -> BottleChecklistRow.Item {
        BottleChecklistRow.Item(
            thumbnail: thumbnails[wine.id],
            beverageType: wine.label.beverageType,
            color: wine.label.color,
            name: wine.label.name,
            details: wine.details,
            inCellar: wine.inCellar,
            isKept: kept.contains(wine.id),
            count: wine.count
        )
    }
}

#Preview {
    NavigationStack {
        BottleChecklistPage(
            wines: DetectedWine.shelf,
            kept: [0, 1, 2, 3],
            thumbnails: [:],
            onAction: { _ in }
        )
    }
}
