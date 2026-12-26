import SwiftUI

/// A free slot on a cave rail, the size of the bottles beside it: a faint outline of a
/// bottle in cool glass, its column, and a plus that says it can be filled.
struct CaveFreeSlotCard: View {
    /// The column ("02"), or the run of free slots a reserve gathers ("C08–42").
    let tag: String
    /// What VoiceOver reads: "A02".
    let spokenPosition: String
    let identifier: String
    var size = CGSize(width: CaveRailCard.width, height: CaveRailCard.height)
    /// False when the slot is read under the card.
    var showsTag = true
    var cornerRadius: CGFloat = 16
    var onTap: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    static let ink = Color(light: 0x254E66, dark: 0xECF5FF)

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Text("Place libre")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(plusFill, in: .circle)
                    .overlay { Circle().strokeBorder(.white.opacity(colorScheme == .dark ? 0.32 : 0.8), lineWidth: 0.7) }
                    .accessibilityHidden(true)
            }
            .padding(.leading, 12)
            .padding(.trailing, 9)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.top, typeSize.isAccessibilitySize ? 44 : 0)
            .background { FreeSlotArt(framing: .card) }
            .overlay(alignment: .topTrailing) {
                if showsTag {
                    HomeWinePosition(position: .slot(tag), compact: true, dense: true)
                        .background(.white.opacity(colorScheme == .dark ? 0.06 : 0.22), in: .rect(cornerRadius: 4))
                        .padding([.top, .trailing], 9)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(Self.ink)
            .frame(width: size.width, height: typeSize.isAccessibilitySize ? nil : size.height)
            .frame(minHeight: size.height)
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text("Emplacement libre \(spokenPosition)"))
        .accessibilityIdentifier(identifier)
    }

    private var plusFill: Color {
        colorScheme == .dark ? Color(hex: 0xE1FAFF).opacity(0.17) : .white.opacity(0.66)
    }
}

#Preview("Places libres") {
    HStack(spacing: 10) {
        CaveFreeSlotCard(tag: "02", spokenPosition: "A02", identifier: "a")
        CaveFreeSlotCard(tag: "C08–42", spokenPosition: "C08–42", identifier: "b")
    }
    .padding()
}
