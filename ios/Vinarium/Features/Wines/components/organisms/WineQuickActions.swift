import SwiftUI

/// Filled cards travel with the location above history. The same fields, when
/// empty, are independent shortcuts alongside the file picker below comments.
struct WineQuickActions: View {
    enum Placement { case summary, shortcuts }
    var placement: Placement = .shortcuts
    let content: WineDetailPage.Content
    var onAction: (WineDetailPage.Action) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var namesSize: CGFloat = 13

    private enum Tile: String, Identifiable {
        case giver, recommendation, company, attachment
        var id: String { rawValue }

        var label: LocalizedStringKey {
            switch self {
            case .giver: "Offert par"
            case .recommendation: "Conseillé par"
            case .company: WinePeopleSheet.Target.company.title
            case .attachment: "Pièce jointe"
            }
        }

        var symbol: String {
            switch self {
            case .giver: "gift"
            case .recommendation: "person.badge.plus"
            case .company: "person.2"
            case .attachment: "paperclip"
            }
        }

        var action: WineDetailPage.Action {
            switch self {
            case .giver: .addPeople(.giver)
            case .recommendation: .editRecommendation
            case .company: .addPeople(.company)
            case .attachment: .addAttachment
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
            case .attachment:
                (Color(light: 0x432773, dark: 0xE3D3FF), Color(light: 0x6B3EB0, dark: 0xC7A6FD),
                 Color(light: 0xE3D6FF, dark: 0x413063), Color(light: 0xF6F1FF, dark: 0x201A2A),
                 Color(hex: 0x45365A))
            }
        }
    }

    private var people: [Tile] {
        [.company, .giver, .recommendation].filter { !contacts(for: $0).isEmpty }
    }

    private func contacts(for tile: Tile) -> [TastingCompanion] {
        switch tile {
        case .company: content.people(for: .company)
        case .giver: content.people(for: .giver)
        case .recommendation: content.recommendation?.person.map { [$0] } ?? []
        case .attachment: []
        }
    }

    private var shortcuts: [Tile] {
        var result: [Tile] = []
        for tile in [Tile.company, .giver, .recommendation] where contacts(for: tile).isEmpty {
            if tile == .company || content.canEdit { result.append(tile) }
        }
        if content.canAttach && (content.attachments.count < 5 || content.isUploadingAttachment) {
            result.append(.attachment)
        }
        return result
    }

    private var stacked: Bool { dynamicTypeSize.isAccessibilitySize }
    private var showMap: Bool { content.canEdit || content.hasLocation }

    @ViewBuilder var body: some View {
        switch placement {
        case .summary:
            let people = people
            if content.slot != nil || showMap || !people.isEmpty {
                // A lone person shares the map's row once the bottle has left
                // the cellar. While in stock the slot keeps its place beside it.
                let paired = !stacked && content.slot == nil && showMap && people.count == 1
                VStack(spacing: 8) {
                    if content.slot != nil || showMap {
                        let layout = stacked
                            ? AnyLayout(VStackLayout(spacing: 10))
                            : AnyLayout(HStackLayout(spacing: paired ? 8 : 10))
                        layout {
                            if let slot = content.slot {
                                CellarStockRow(
                                    position: slot.position, status: slot.status,
                                    cellarName: slot.cellarName, grid: slot.grid,
                                    onTap: { onAction(.move) }
                                )
                            }
                            if showMap {
                                WineLocationMap(
                                    placeName: content.placeName,
                                    latitude: content.latitude, longitude: content.longitude,
                                    fullWidth: stacked || (content.slot == nil && !paired),
                                    canEdit: content.canEdit,
                                    onTap: { onAction(content.latitude != nil && content.longitude != nil ? .showLocation : .editLocation) }
                                )
                            }
                            if paired, let person = people.first {
                                button(person, compact: false)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    if !paired && !people.isEmpty {
                        row(people)
                    }
                }
                .padding(.horizontal, -4)
                .padding(.top, 19)
            }
        case .shortcuts:
            let shortcuts = shortcuts
            if !shortcuts.isEmpty {
                VStack(spacing: 19) {
                    divider
                    if shortcuts.count == 4 {
                        VStack(spacing: 8) {
                            row(Array(shortcuts.prefix(2)))
                            row(Array(shortcuts.suffix(2)))
                        }
                    } else {
                        row(shortcuts)
                    }
                }
                .padding(.top, 21)
            }
        }
    }

    private func row(_ tiles: [Tile]) -> some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            ForEach(tiles) { tile in
                button(tile, compact: !stacked && tiles.count == 3)
            }
            if !stacked && tiles.count == 1 && placement == .shortcuts {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func button(_ tile: Tile, compact: Bool) -> some View {
        let colors = tile.colors
        let uploading = tile == .attachment && content.isUploadingAttachment
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        let contacts = contacts(for: tile)
        let readOnly = !contacts.isEmpty && tile != .company && !content.canEdit
        return Button { onAction(tile.action) } label: {
            Group {
                if contacts.isEmpty {
                    shortcutLabel(tile, uploading: uploading)
                } else {
                    peopleLabel(tile, contacts: contacts, compact: compact)
                }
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
        .disabled(uploading || readOnly)
        .accessibilityIdentifier(tile == .attachment ? "add-attachment-button" : "wine-add-\(tile.rawValue)")
    }

    private func peopleLabel(_ tile: Tile, contacts: [TastingCompanion], compact: Bool) -> some View {
        let colors = tile.colors
        let count = String(localized: "\(contacts.count) personnes")
        return VStack(alignment: .leading, spacing: 8) {
            CompanionAvatars(
                people: contacts, size: compact ? (contacts.count > 2 ? 26 : 33) : 36,
                border: colors.end, overflowInk: colors.end, overflowFill: colors.ink
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(tile.label)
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

    private func shortcutLabel(_ tile: Tile, uploading: Bool) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .top) {
                Image(systemName: tile.symbol)
                    .font(.system(size: 21, weight: .medium))
                    .frame(width: 25, height: 25)
                    .foregroundStyle(tile.colors.icon)
                Spacer(minLength: 0)
                if uploading {
                    ProgressView().controlSize(.small)
                } else {
                    plus
                }
            }
            .accessibilityHidden(true)
            Text(tile.label)
                .font(.subheadline.weight(.semibold))
                .tracking(-0.4)
                .lineLimit(stacked ? nil : 1)
                .minimumScaleFactor(0.74)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 12)
    }

    private var plus: some View {
        Image(systemName: "plus")
            .font(.system(size: 11, weight: .medium))
            .frame(width: 19, height: 19)
            .background(ForegroundStyle().opacity(0.09), in: .circle)
            .accessibilityHidden(true)
    }

    private var divider: some View {
        let ink: Color = colorScheme == .dark ? .white : .black
        let line = LinearGradient(
            colors: [.clear, ink.opacity(0.6)],
            startPoint: .leading, endPoint: .trailing
        )
        return HStack(spacing: 12) {
            line.frame(height: 1)
            Path { path in
                path.move(to: CGPoint(x: 12, y: 7))
                path.addQuadCurve(to: CGPoint(x: 6, y: 2), control: CGPoint(x: 11, y: 2))
                path.move(to: CGPoint(x: 12, y: 6))
                path.addQuadCurve(to: CGPoint(x: 20, y: 2), control: CGPoint(x: 14, y: 1))
                path.addQuadCurve(to: CGPoint(x: 12, y: 6), control: CGPoint(x: 19, y: 7))
                for (x, y) in [(6, 9), (12, 9), (18, 9), (9, 14), (15, 14), (12, 19)] {
                    path.addEllipse(in: CGRect(x: CGFloat(x) - 2.55, y: CGFloat(y) - 2.55, width: 5.1, height: 5.1))
                }
            }
            .stroke(ink, style: StrokeStyle(lineWidth: 1.45, lineCap: .round))
            .frame(width: 24, height: 24)
            .scaleEffect(20.0 / 24)
            .frame(width: 20, height: 20)
            line.frame(height: 1).rotationEffect(.degrees(180))
        }
        .padding(.horizontal, 2)
        .accessibilityHidden(true)
    }
}

#Preview {
    WineQuickActions(content: .preview, onAction: { _ in }).padding()
}
