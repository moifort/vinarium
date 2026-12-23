import SwiftUI

/// A tag of the cave's search, told apart by its shape: a drink is a capsule in its colour,
/// a moment to open a notched ribbon with its icon, a place the outlined slot tag used
/// everywhere else.
struct CaveSearchTagLabel: View {
    let tag: CaveSearchTag
    /// Chosen by a first press on delete, before a second one removes it.
    var isSelected = false

    @ScaledMetric(relativeTo: .subheadline) private var textSize = 14.0
    @ScaledMetric(relativeTo: .subheadline) private var height = 26.0

    var body: some View {
        drawing
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: selectionRadius)
                        .strokeBorder(.tint, lineWidth: 2)
                        .padding(-3)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: tag.name))
    }

    @ViewBuilder
    private var drawing: some View {
        switch tag {
        case let .drink(drink):
            Text(verbatim: drink.label)
                .font(.system(size: textSize, weight: .semibold))
                .tracking(-0.2)
                .lineLimit(1)
                .foregroundStyle(drink.ink)
                .padding(.horizontal, 11)
                .frame(minHeight: height)
                .background { if drink == .sparkling { Bubbles() } }
                .background(drink.fill, in: .capsule)
                .overlay { if drink == .sparkling { Capsule().strokeBorder(Color(hex: 0xD9C98F), lineWidth: 1) } }
        case let .moment(moment):
            HStack(spacing: 5) {
                Image(systemName: moment.symbol)
                    .font(.system(size: textSize - 2, weight: .semibold))
                Text(verbatim: moment.label)
                    .font(.system(size: textSize, weight: .semibold))
                    .tracking(-0.2)
            }
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.leading, 8)
            .padding(.trailing, 15)
            .frame(minHeight: height)
            .background(moment.fill, in: Ribbon())
        case .place:
            HomeWinePosition(position: .slot(tag.position), large: true)
                .foregroundStyle(Color(light: 0x8B2442, dark: 0xD2D0D5))
        }
    }

    private var selectionRadius: CGFloat {
        if case .drink = tag { return height / 2 + 3 }
        return 7
    }

    /// Cut in a V on the right, as a ribbon's end.
    private struct Ribbon: Shape {
        func path(in rect: CGRect) -> Path {
            let radius = 4.0
            let notch = 7.0
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - notch, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - radius), control: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }

    /// What sets a sparkling wine's pale capsule apart from a white's.
    private struct Bubbles: View {
        private static let spots: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
            (0.07, 0.68, 3.5), (0.13, 0.30, 2.5), (0.30, 0.86, 2.5), (0.55, 0.12, 2.5),
            (0.74, 0.88, 3), (0.88, 0.28, 3.5), (0.94, 0.62, 2.5),
        ]

        var body: some View {
            Canvas { context, size in
                for spot in Self.spots {
                    let rect = CGRect(
                        x: spot.x * size.width - spot.size / 2, y: spot.y * size.height - spot.size / 2,
                        width: spot.size, height: spot.size
                    )
                    context.stroke(Path(ellipseIn: rect), with: .color(Color(hex: 0xB8963E)), lineWidth: 0.9)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

extension CaveSearchTag.Drink {
    /// The same in both appearances: it is the drink's own colour.
    var fill: Color { Color(hex: fillHex) }

    private var fillHex: UInt32 {
        switch self {
        case .red: 0x97203C
        case .white: 0xE8D58C
        case .rosé: 0xF3AB99
        case .sparkling: 0xF6EFD2
        case .spirit: 0x7A4A22
        case .whisky: 0xA35C22
        case .rum: 0x5F2F18
        case .gin: 0xBFE0E2
        case .vodka: 0xD5DEE6
        case .cognac: 0x8E4317
        case .armagnac: 0x74391F
        case .tequila: 0xD8C46A
        case .liqueur: 0x7B3558
        case .eauDeVie: 0xD3E0D2
        case .beer: 0xEDB83B
        case .sake: 0xD9D9C7
        case .cider: 0x9EBF38
        }
    }

    var ink: Color {
        switch self {
        case .red, .spirit, .whisky, .rum, .cognac, .armagnac, .liqueur: .white
        case .rosé: Color(hex: 0x4C1A0E)
        case .white, .sparkling, .gin, .vodka, .tequila, .eauDeVie, .beer, .sake, .cider: Color(hex: 0x33290A)
        }
    }
}

extension CaveSearchTag.Moment {
    var symbol: String {
        switch self {
        case .ready: "wineglass.fill"
        case .soon: "hourglass.bottomhalf.filled"
        case .keep: "lock.fill"
        }
    }

    var fill: Color {
        switch self {
        case .ready: Color(hex: 0x1D7A49)
        case .soon: Color(hex: 0xB65500)
        case .keep: Color(hex: 0x4D5689)
        }
    }
}

#Preview {
    let drinks = CaveSearchTag.Drink.allCases.map(CaveSearchTag.drink)
    let rest = CaveSearchTag.Moment.allCases.map(CaveSearchTag.moment) + [.place(row: "A", col: nil), .place(row: "A", col: 2)]
    VStack(alignment: .leading, spacing: 14) {
        ForEach([Array(drinks.prefix(5)), Array(drinks.dropFirst(5).prefix(5)), Array(drinks.dropFirst(10)), rest], id: \.self) { line in
            HStack(spacing: 8) { ForEach(line, id: \.self) { CaveSearchTagLabel(tag: $0) } }
        }
        HStack(spacing: 14) { ForEach([drinks[0]] + rest.suffix(3), id: \.self) { CaveSearchTagLabel(tag: $0, isSelected: true) } }
    }
    .padding()
}
