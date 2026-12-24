import SwiftUI

/// One line of the checklist: the bottle as it was read (a tap corrects it), and how
/// many of them on the right. A line dropped keeps its place, faded, with a way back.
struct BottleChecklistRow: View {
    struct Item {
        let look: WineSheetPreview
        let producer: String?
        let name: String
        let details: String
        let inCellar: Int
        let isKept: Bool
        let count: Int
        /// The wine cases of the line, none for loose bottles.
        var cases = 0
        /// The case does not say how many bottles it holds.
        var needsCount = false
    }

    let item: Item
    var maxCount = 60
    let onCount: (Int) -> Void
    let onRestore: () -> Void
    let onCorrect: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line
            if item.isKept, item.needsCount {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Combien de bouteilles ?")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.scanWarning)
                    CaseSizeChoices(cases: item.cases, onCount: onCount)
                }
                .padding(.leading, Self.bottleColumn + 10)
                .padding(.bottom, 13)
            }
        }
    }

    @ViewBuilder private var line: some View {
        // Side by side, the largest letters would leave the name a word per line.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 7))
        layout {
            Button(action: onCorrect) { bottle }
                .buttonStyle(.plain)
                .opacity(item.isKept ? 1 : 0.54)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Corriger")
            if item.isKept {
                if !item.needsCount {
                    BottleCountStepper(count: item.count, maxCount: maxCount, onCount: onCount)
                }
            } else {
                Button(action: onRestore) {
                    Group {
                        if item.count > 1, !item.needsCount { Text("Rétablir (\(item.count))") } else { Text("Rétablir") }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.wineInk)
                    .frame(minHeight: 44)
                    .padding(.leading, 8)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 9)
        .frame(minHeight: 102)
    }

    private var bottle: some View {
        HStack(spacing: 10) {
            ScannedBottleView(look: item.look, height: 84, maxWidth: 52)
                .frame(width: Self.bottleColumn)
            VStack(alignment: .leading, spacing: 3) {
                if let producer = item.producer {
                    Text(verbatim: producer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Text(verbatim: item.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(verbatim: item.details)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if item.cases > 0 { CaseTag(count: item.cases).padding(.top, 2) }
                if item.inCellar > 0 {
                    Text("\(item.inCellar) déjà en cave")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.wineInk)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    /// The column the bottles stand in; the lines between rows start after it.
    nonisolated static let bottleColumn: CGFloat = 49
}

/// How many bottles of one line: the number between its minus and plus. Below one, the
/// line is dropped.
struct BottleCountStepper: View {
    let count: Int
    /// Below it, the minus rests.
    var minCount = 0
    let maxCount: Int
    var ground = Color(.secondarySystemBackground)
    let onCount: (Int) -> Void

    /// On a dark ground the wine red sinks into the capsule.
    private static let sign = Color(light: 0x8B2442, dark: 0xFFFFFF)

    var body: some View {
        HStack(spacing: 0) {
            button("minus") { onCount(count - 1) }
                .disabled(count <= minCount)
                .opacity(count <= minCount ? 0.38 : 1)
            Text(verbatim: "\(count)")
                .font(.callout.weight(.semibold).monospacedDigit())
                .fixedSize()
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText(value: Double(count)))
            button("plus") { onCount(count + 1) }
                .disabled(count >= maxCount)
                .opacity(count >= maxCount ? 0.38 : 1)
        }
        .frame(width: 102, height: 44)
        .background { Capsule().fill(ground).frame(height: 36) }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bouteilles")
        .accessibilityValue(Text(verbatim: "\(count)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if count < maxCount { onCount(count + 1) }
            case .decrement: if count > minCount { onCount(count - 1) }
            @unknown default: break
            }
        }
    }

    private func button(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Self.sign)
                .frame(width: 38, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    List {
        ForEach(DetectedWine.mixed) { wine in
            BottleChecklistRow(
                item: .init(
                    look: wine.look, producer: wine.producer, name: wine.label.name, details: wine.details,
                    inCellar: wine.inCellar, isKept: wine.id != 1, count: wine.count
                ),
                onCount: { _ in }, onRestore: {}, onCorrect: {}
            )
        }
    }
    .listStyle(.plain)
}
