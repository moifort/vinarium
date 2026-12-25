import SwiftUI

/// One tile of what surrounds a bottle: who gave it, who recommended it, who shared it,
/// where it was tasted, or a file to join. Empty, it shows its symbol and a plus; filled,
/// the people's portraits and names.
struct WineActionTile: View {
    let kind: Kind
    var people: [TastingCompanion] = []
    /// Three to a row.
    var compact = false
    var isWorking = false
    /// Something was written without naming anyone: a recommendation's words alone.
    var isFilled = false
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var namesSize: CGFloat = 13

    private var stacked: Bool { dynamicTypeSize.isAccessibilitySize }

    enum Kind: String, Identifiable {
        case giver, recommendation, company, place, attachment
        var id: String { rawValue }

        var label: LocalizedStringKey {
            switch self {
            case .giver: "Offert par"
            case .recommendation: "Conseillé par"
            case .company: WinePeopleSheet.Target.company.title
            case .place: "Lieu"
            case .attachment: "Pièce jointe"
            }
        }

        var symbol: Image {
            switch self {
            case .giver: Image(systemName: "gift")
            case .recommendation: Image(systemName: "person.badge.plus")
            case .company: Image(systemName: "person.2")
            case .place: Image("place.fill")
            case .attachment: Image(systemName: "paperclip")
            }
        }

        var colors: (ink: Color, icon: Color, start: Color, end: Color, darkEdge: Color) {
            switch self {
            case .giver:
                (Color(light: 0x681C39, dark: 0xFFD7E0), Color(light: 0xA1224D, dark: 0xED829E),
                 Color(light: 0xFFD3DF, dark: 0x542432), Color(light: 0xFFF0F4, dark: 0x1D161A),
                 Color(hex: 0x562735))
            case .recommendation:
                (Color(light: 0x713509, dark: 0xFFDFAE), Color(light: 0x92450A, dark: 0xFFB75A),
                 Color(light: 0xFFE0AE, dark: 0x573718), Color(light: 0xFFF6E7, dark: 0x201B16),
                 Color(hex: 0x523C23))
            case .company:
                (Color(light: 0x155346, dark: 0xBCF1E3), Color(light: 0x086A56, dark: 0x76DFC5),
                 Color(light: 0xBFEADE, dark: 0x184D42), Color(light: 0xEDF9F5, dark: 0x142320),
                 Color(hex: 0x265347))
            case .place:
                (Color(light: 0x123F6B, dark: 0xCFE6FF), Color(light: 0x1762A8, dark: 0x7FBCF5),
                 Color(light: 0xC6E0FB, dark: 0x1D4166), Color(light: 0xEFF6FE, dark: 0x151F29),
                 Color(hex: 0x2A4A68))
            case .attachment:
                (Color(light: 0x432773, dark: 0xE3D3FF), Color(light: 0x6B3EB0, dark: 0xC7A6FD),
                 Color(light: 0xE3D6FF, dark: 0x413063), Color(light: 0xF6F1FF, dark: 0x201A2A),
                 Color(hex: 0x45365A))
            }
        }
    }

    var body: some View {
        let colors = kind.colors
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        Button(action: action) {
            Group {
                if people.isEmpty { shortcutLabel } else { peopleLabel(people) }
            }
            .frame(maxWidth: .infinity, maxHeight: stacked ? nil : .infinity, alignment: .leading)
            .foregroundStyle(colors.ink)
            .background(EllipticalGradient(colors: [colors.start, colors.end], center: .topLeading, endRadiusFraction: 0.9), in: shape)
            .overlay {
                if colorScheme == .dark {
                    shape.strokeBorder(colors.darkEdge, lineWidth: 1)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(kind == .attachment ? "add-attachment-button" : "wine-add-\(kind.rawValue)")
    }

    private func peopleLabel(_ contacts: [TastingCompanion]) -> some View {
        let colors = kind.colors
        let count = String(localized: "\(contacts.count) personnes")
        return VStack(alignment: .leading, spacing: 8) {
            CompanionAvatars(
                people: contacts, size: compact ? (contacts.count > 2 ? 26 : 33) : 36,
                border: colors.end, overflowInk: colors.end, overflowFill: colors.ink
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.label)
                    .font(.subheadline.weight(.semibold))
                    .tracking(-0.4)
                    .lineLimit(stacked ? nil : 1)
                    .minimumScaleFactor(0.74)
                ViewThatFits(in: .horizontal) {
                    if contacts.count <= 2 {
                        Text(verbatim: contacts.firstNames).fixedSize()
                    }
                    Text(verbatim: contacts.count == 1 ? contacts.firstNames : count)
                        .lineLimit(stacked ? nil : 1)
                }
                .font(.system(size: namesSize))
                .foregroundStyle(colors.ink.opacity(0.85))
                .accessibilityLabel(Text(verbatim: contacts.names.formatted(.list(type: .and))))
            }
        }
        .padding(.horizontal, compact ? 9 : 13)
        .padding(.vertical, 11)
        .frame(minHeight: 94)
    }

    private var shortcutLabel: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .top) {
                kind.symbol
                    .font(.system(size: 21, weight: .medium))
                    .frame(width: 25, height: 25)
                    .foregroundStyle(kind.colors.icon)
                Spacer(minLength: 0)
                if isWorking {
                    ProgressView().controlSize(.small)
                } else {
                    badge
                }
            }
            .accessibilityHidden(true)
            Text(kind.label)
                .font(.subheadline.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(stacked ? nil : 1)
                .minimumScaleFactor(0.74)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 12)
    }

    private var badge: some View {
        Image(systemName: isFilled ? "checkmark" : "plus")
            .font(.system(size: 11, weight: .medium))
            .frame(width: 19, height: 19)
            .background(ForegroundStyle().opacity(0.09), in: .circle)
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 8) {
        WineActionTile(kind: .giver) {}
        WineActionTile(kind: .recommendation, people: [.init(name: "Camille Roy")]) {}
        WineActionTile(kind: .place) {}
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding()
}
