import SwiftUI

/// The shortcuts disappear once their details are recorded. Files remain addable
/// up to the server's limit, even when the history already contains thumbnails.
struct WineQuickActions: View {
    let content: WineDetailPage.Content
    var onAction: (WineDetailPage.Action) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private enum Tile: String, Identifiable {
        case giver, recommendation, company, attachment
        var id: String { rawValue }

        var label: LocalizedStringKey {
            switch self {
            case .giver: "Offert par"
            case .recommendation: "Conseillé par"
            case .company: "Dégusté avec"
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

    private var tiles: [Tile] {
        var result: [Tile] = []
        if content.canEdit && !content.hasGiver { result.append(.giver) }
        if content.canEdit && content.recommendation == nil { result.append(.recommendation) }
        if content.consumption?.date != nil && !content.hasTastingCompany { result.append(.company) }
        if content.canAttach && (content.attachments.count < 5 || content.isUploadingAttachment) {
            result.append(.attachment)
        }
        return result
    }

    var body: some View {
        let tiles = tiles
        if !tiles.isEmpty {
            let count = dynamicTypeSize.isAccessibilitySize ? 1 : (tiles.count == 4 ? 2 : tiles.count)
            VStack(spacing: 19) {
                divider
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: count), spacing: 8) {
                    ForEach(tiles) { tile in
                        button(tile)
                    }
                }
            }
            .padding(.top, 21)
        }
    }

    private func button(_ tile: Tile) -> some View {
        let colors = tile.colors
        let uploading = tile == .attachment && content.isUploadingAttachment
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        return Button { onAction(tile.action) } label: {
            VStack(alignment: .leading, spacing: 15) {
                HStack(alignment: .top) {
                    Image(systemName: tile.symbol)
                        .font(.system(size: 21, weight: .medium))
                        .frame(width: 25, height: 25)
                        .foregroundStyle(colors.icon)
                    Spacer(minLength: 0)
                    if uploading {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .medium))
                            .frame(width: 19, height: 19)
                            .background(colors.ink.opacity(0.09), in: .circle)
                    }
                }
                .accessibilityHidden(true)
                Text(tile.label)
                    .font(.subheadline.weight(.semibold))
                    .tracking(-0.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
            }
            .foregroundStyle(colors.ink)
            .padding(.horizontal, 9)
            .padding(.vertical, 12)
            .background(EllipticalGradient(colors: [colors.start, colors.end], center: .topLeading, endRadiusFraction: 0.9), in: shape)
            .overlay {
                if colorScheme == .dark {
                    shape.strokeBorder(colors.darkEdge, lineWidth: 1)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(uploading)
        .accessibilityIdentifier(tile == .attachment ? "add-attachment-button" : "wine-add-\(tile.rawValue)")
    }

    private var divider: some View {
        let line = LinearGradient(
            colors: [.clear, colorScheme == .dark ? Color(hex: 0x713348) : .black.opacity(0.6)],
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
            .stroke(Color(light: 0x000000, dark: 0xCE6985), style: StrokeStyle(lineWidth: 1.45, lineCap: .round))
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
