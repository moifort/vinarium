import SwiftUI
import UIKit

/// How a wine gets in, chosen on this sheet and acted on once it is closed:
/// the scanner and the picker are presentations of their own and would fight
/// the sheet on its way out.
enum AddWineSource {
    case camera
    /// A photo of several bottles, read in one go.
    case several
    case library
    case text(String)
}

/// The sheet behind the tab bar's scan button: one bottle or a whole batch
/// with the camera, a photo from the library, or the wine named in words.
/// The library is opened only on demand, so the sheet asks for no access.
struct AddWineSheet: View {
    @Binding var description: String
    var onCamera: () -> Void = {}
    var onSeveral: () -> Void = {}
    var onAllPhotos: () -> Void = {}
    var onText: (String) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @FocusState private var descriptionFocused: Bool

    /// Scaled with the text, so a larger size grows the sheet instead of
    /// cutting its labels.
    @ScaledMetric(relativeTo: .body) private var tileHeight: CGFloat = 132
    @ScaledMetric(relativeTo: .title3) private var closeSide: CGFloat = 36
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 52
    private static let maxDescriptionLength = 300
    private let padding: CGFloat = 20

    /// The sheet asks for exactly what it lays out. The last term is the home
    /// indicator's own room.
    private var sheetHeight: CGFloat {
        padding + closeSide + padding + tileHeight + padding + rowHeight * 2 + 1 + padding + 34
    }

    /// UI tests stub the camera with a bundled label (`-UITestPhoto`).
    private var isUITest: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITestPhoto")
    }

    /// The camera tiles show only where there is a camera: on a simulator the
    /// scanner would open on a black screen. UI tests stub it, so they keep them.
    private var hasCamera: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera) || isUITest
    }

    var body: some View {
        VStack(alignment: .leading, spacing: padding) {
            header
            if hasCamera {
                tiles
            }
            otherWays
        }
        .padding(padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(sheetHeight), .large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .frame(width: closeSide, height: closeSide)
                    .background(Color(.secondarySystemBackground), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fermer")
            .accessibilityIdentifier("add-wine-close")

            Text("Ajouter un vin")
                .font(.title3.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
    }

    private var tiles: some View {
        HStack(spacing: 12) {
            tile(
                title: "Une bouteille",
                caption: "Scanner l'étiquette",
                bottles: 1,
                identifier: "add-wine-camera",
                action: onCamera
            )
            tile(
                title: "Plusieurs bouteilles",
                caption: "Une photo du lot",
                bottles: 2,
                identifier: "add-wine-several",
                action: onSeveral
            )
        }
    }

    private func tile(
        title: LocalizedStringKey,
        caption: LocalizedStringKey,
        bottles: Int,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                BottleOutlines(count: bottles)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                    .frame(width: 40, height: 38)
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: tileHeight)
            .foregroundStyle(.primary)
            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 18))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    /// A photo already taken, or the wine named in words: the arrow sends the
    /// name alone; a photo chosen afterwards carries it along.
    private var otherWays: some View {
        VStack(spacing: 0) {
            Button { onAllPhotos() } label: {
                HStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle")
                        .frame(width: 24)
                    Text("Choisir une photo")
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .frame(minHeight: rowHeight)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("add-wine-library")

            Divider().padding(.leading, 36)

            HStack(spacing: 12) {
                Image(systemName: "character.cursor.ibeam")
                    .frame(width: 24)
                TextField("Saisir le nom du vin", text: $description)
                    .focused($descriptionFocused)
                    .submitLabel(.search)
                    .onSubmit(submitDescription)
                    .accessibilityIdentifier("add-wine-description")
                    // The server takes up to 300 characters: past that, typing
                    // stops rather than the scan failing.
                    .onChange(of: description) { _, text in
                        if text.count > Self.maxDescriptionLength {
                            description = String(text.prefix(Self.maxDescriptionLength))
                        }
                    }
                if !trimmedDescription.isEmpty {
                    Button(action: submitDescription) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.tint)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Rechercher")
                    .accessibilityIdentifier("add-wine-description-search")
                }
            }
            .frame(minHeight: rowHeight)
            .contentShape(.rect)
            .onTapGesture { descriptionFocused = true }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 18))
    }

    private var trimmedDescription: String {
        description.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func submitDescription() {
        guard !trimmedDescription.isEmpty else { return }
        onText(trimmedDescription)
    }
}

/// One bottle, or two side by side, drawn as an outline for the tiles.
private struct BottleOutlines: Shape {
    let count: Int

    func path(in rect: CGRect) -> Path {
        // Drawn on a 42 × 40 grid, one bottle 13 wide, the pair 30 wide.
        let scale = min(rect.width / 42, rect.height / 40)
        let width = (count > 1 ? 30 : 13) * scale
        let startX = rect.midX - width / 2
        var path = Path()
        for index in 0 ..< count {
            let x = startX + CGFloat(index) * 17 * scale
            func p(_ px: CGFloat, _ py: CGFloat) -> CGPoint {
                CGPoint(x: x + (px - 8) * scale, y: rect.minY + py * scale)
            }
            path.move(to: p(12, 3))
            path.addLine(to: p(17, 3))
            path.addLine(to: p(17, 12))
            path.addQuadCurve(to: p(21, 19), control: p(17, 15))
            path.addLine(to: p(21, 36))
            path.addLine(to: p(8, 36))
            path.addLine(to: p(8, 19))
            path.addQuadCurve(to: p(12, 12), control: p(12, 15))
            path.closeSubpath()
            path.move(to: p(8, 23))
            path.addLine(to: p(21, 23))
            path.move(to: p(8, 31))
            path.addLine(to: p(21, 31))
        }
        return path
    }
}

#Preview {
    Color(.systemGroupedBackground)
        .sheet(isPresented: .constant(true)) {
            AddWineSheet(description: .constant(""))
        }
}
