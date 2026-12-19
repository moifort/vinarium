import SwiftUI

/// The compact slot on both home rails. Keep the actual cellar coordinate intact
/// for VoiceOver and the rest of the app, and pad only a single-digit column.
struct HomeWinePosition: View {
    let position: String

    var body: some View {
        let row = position.prefix(while: \.isLetter)
        let column = position.dropFirst(row.count)
        HStack(spacing: 2.5) {
            if !row.isEmpty, !column.isEmpty, column.allSatisfy(\.isNumber) {
                Text(verbatim: String(row)).bold()
                Rectangle().fill(ForegroundStyle().opacity(0.38)).frame(width: 1, height: 11)
                Text(verbatim: column.count == 1 ? "0" + column : String(column))
            } else {
                Text(verbatim: position)
            }
        }
        .font(.system(size: 13, weight: .medium, design: .monospaced))
        .lineLimit(1)
        .padding(.horizontal, 4)
        .frame(minWidth: 40, minHeight: 20)
        .overlay {
            RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Position \(position)"))
    }
}

/// The corner of a bottle taken out of the cellar, drawn as the slot it no longer holds.
struct HomeWineExit: View {
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "arrow.up.right")
                .font(.system(size: 10, weight: .semibold))
            Text("Sortie")
        }
        .font(.system(size: 13, weight: .medium))
        .lineLimit(1)
        .padding(.horizontal, 5)
        .frame(minHeight: 20)
        .overlay {
            RoundedRectangle(cornerRadius: 4).strokeBorder(ForegroundStyle().opacity(0.56), lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Sortie"))
    }
}

/// Render the shadow and the favorite's progressive fade only when the artwork
/// changes. The backing image stays transparent over both appearances.
struct HomeWineArtwork: View {
    let item: HomeWineList.Item
    var favorite = false

    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable()
            } else {
                Color.clear
            }
        }
        .aspectRatio(favorite ? 175.0 / 285 : 72.0 / 84, contentMode: .fit)
        .accessibilityHidden(true)
        .task(id: item) {
            let renderer = ImageRenderer(content: artwork.environment(\.displayScale, displayScale))
            renderer.scale = displayScale
            image = renderer.uiImage
        }
    }

    private var artwork: some View {
        let bottle = BottleArtwork(
            style: item.style, producer: item.producer, name: item.name, vintage: item.vintage,
            appellation: item.appellation, classification: item.classification, height: favorite ? 210 : 74
        )
        .rotationEffect(.degrees(favorite ? 8 : 12))
        .frame(width: favorite ? 175 : 72, height: favorite ? 285 : 84, alignment: .top)
        .offset(y: favorite ? 10 : 5)

        return ZStack {
            if favorite {
                let fade = LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.61),
                        .init(color: .black.opacity(0.15), location: 0.66),
                        .init(color: .black.opacity(0.85), location: 0.77),
                        .init(color: .black, location: 0.82),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                bottle.mask {
                    Color.white.overlay { fade.blendMode(.destinationOut) }.compositingGroup()
                }
                bottle.blur(radius: 12).mask(fade)
            } else {
                bottle
            }
        }
    }
}

#Preview {
    HStack {
        HomeWinePosition(position: "A4")
        HomeWinePosition(position: "B12")
        HomeWineArtwork(item: DashboardPage.Content.sample.favorites[0], favorite: true)
            .frame(width: 175)
    }
}
