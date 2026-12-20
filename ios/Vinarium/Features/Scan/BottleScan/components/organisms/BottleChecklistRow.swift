import SwiftUI
import UIKit

/// One wine of the checklist: its bottle cut from the photo, what the label
/// says, a tick and how many bottles to add. An unreadable label asks to be
/// named instead and carries no tick until it is.
struct BottleChecklistRow: View {
    struct Item {
        let thumbnail: UIImage?
        let beverageType: BeverageType
        let color: WineColor?
        let producer: String?
        let name: String
        let details: String?
        let inCellar: Int
        let isNamed: Bool
        let isKept: Bool
        let count: Int
    }

    let item: Item
    var maxCount = 24
    let onToggle: () -> Void
    let onCount: (Int) -> Void
    let onCorrect: () -> Void

    @ScaledMetric(relativeTo: .body) private var thumbWidth: CGFloat = 40
    @ScaledMetric(relativeTo: .body) private var thumbHeight: CGFloat = 64

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: item.isNamed ? onToggle : onCorrect) {
                HStack(alignment: .top, spacing: 12) {
                    thumbnail
                    if item.isNamed { label } else { unreadable }
                    Spacer(minLength: 8)
                    if item.isNamed {
                        Image(systemName: item.isKept ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .foregroundStyle(item.isKept ? Color.accentColor : Color.secondary)
                            .accessibilityLabel(item.isKept ? "Gardé" : "Écarté")
                    } else {
                        Image(systemName: "pencil.circle")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if item.isNamed && item.isKept {
                HStack {
                    Button("Corriger", action: onCorrect)
                        .font(.subheadline)
                    Spacer()
                    Stepper(value: Binding(get: { item.count }, set: onCount), in: 1 ... maxCount) {
                        Text("\(item.count) bouteilles")
                            .font(.subheadline)
                            .monospacedDigit()
                    }
                    .fixedSize()
                }
                .padding(.leading, thumbWidth + 12)
            }
        }
        .padding(.vertical, 4)
    }

    private var thumbnail: some View {
        Group {
            if let image = item.thumbnail {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.secondarySystemBackground)
                    .overlay {
                        Image(systemName: "wineglass")
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: thumbWidth, height: thumbHeight)
        .clipShape(.rect(cornerRadius: 6))
        .accessibilityHidden(true)
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let producer = item.producer {
                ProducerOverline(producer: producer)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                BeverageBadge(beverageType: item.beverageType, color: item.color)
                Text(item.name)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let details = item.details {
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if item.inCellar > 0 {
                Text("Déjà en cave · \(item.inCellar)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.orange.opacity(0.15), in: .capsule)
                    .padding(.top, 2)
            }
        }
    }

    private var unreadable: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Étiquette illisible")
                .font(.headline)
            Text("Touchez pour saisir le vin")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    List {
        BottleChecklistRow(
            item: .init(
                thumbnail: nil, beverageType: .wine, color: .red, producer: "Domaine Belle",
                name: "Les Pierrelles", details: "2020 · Crozes-Hermitage", inCellar: 2,
                isNamed: true, isKept: true, count: 3
            ),
            onToggle: {}, onCount: { _ in }, onCorrect: {}
        )
        BottleChecklistRow(
            item: .init(
                thumbnail: nil, beverageType: .wine, color: .white, producer: "Joseph Drouhin",
                name: "Clos des Mouches", details: "2019 · Beaune Premier Cru", inCellar: 0,
                isNamed: true, isKept: false, count: 2
            ),
            onToggle: {}, onCount: { _ in }, onCorrect: {}
        )
        BottleChecklistRow(
            item: .init(
                thumbnail: nil, beverageType: .wine, color: nil, producer: nil, name: "",
                details: nil, inCellar: 0, isNamed: false, isKept: false, count: 1
            ),
            onToggle: {}, onCount: { _ in }, onCorrect: {}
        )
    }
}
