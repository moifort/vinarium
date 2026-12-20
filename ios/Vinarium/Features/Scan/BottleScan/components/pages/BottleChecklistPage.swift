import SwiftUI
import UIKit

/// What the photo showed, one line per wine: ticked when readable, counted
/// from the bottles seen, corrected or named by a tap. The button adds every
/// bottle kept, then places them one by one.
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

    private var keptBottles: Int {
        wines.filter { kept.contains($0.id) }.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        List {
            Section {
                ForEach(wines) { wine in
                    BottleChecklistRow(
                        item: item(for: wine),
                        maxCount: maxBottles,
                        onToggle: { onAction(.toggle(wine.id)) },
                        onCount: { onAction(.count(wine.id, $0)) },
                        onCorrect: { onAction(.correct(wine.id)) }
                    )
                    .accessibilityIdentifier("bottle-row-\(wine.id)")
                }
            } header: {
                Text("\(wines.count) vins trouvés")
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
                    .textCase(nil)
                    .padding(.bottom, 4)
            }
        }
        .safeAreaInset(edge: .bottom) { addBar }
        .navigationTitle("Plusieurs bouteilles")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) { onAction(.close) }
            }
            ToolbarItem(placement: .primaryAction) {
                ToolbarIconButton(title: "Reprendre la photo", systemImage: "camera") { onAction(.retake) }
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
                Text("Ranger \(keptBottles) bouteilles")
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
            producer: ProducerOverline.text(for: wine.label.domain, name: wine.label.name),
            name: wine.label.name,
            details: wine.details,
            inCellar: wine.inCellar,
            isNamed: wine.isNamed,
            isKept: kept.contains(wine.id),
            count: wine.count
        )
    }
}

#Preview {
    NavigationStack {
        BottleChecklistPage(
            wines: DetectedWine.shelf,
            kept: [0, 1, 3],
            thumbnails: [:],
            onAction: { _ in }
        )
    }
}
