import MapKit
import SwiftUI

/// The tasting place shares a row with the cellar or fills it once the bottle is out.
struct WineLocationMap: View {
    let placeName: String?
    let latitude: Double?
    let longitude: Double?
    var fullWidth = false
    var canEdit = true
    let onTap: () -> Void

    private var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var body: some View {
        // A placed pin opens the map for everyone; an empty tile only for its owner.
        if canEdit || coordinate != nil {
            Button(action: onTap) { tile }
                .buttonStyle(.plain)
                .accessibilityIdentifier(coordinate == nil ? "wine-detail-add-location" : "wine-detail-location")
        } else {
            tile.accessibilityIdentifier("wine-detail-location")
        }
    }

    private var tile: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                if coordinate == nil {
                    Image("place.fill")
                        .font(.title3)
                        .foregroundStyle(Color.wineInk)
                }
                Spacer(minLength: 0)
                if canEdit || coordinate != nil {
                    TileChevron()
                }
            }
            Spacer(minLength: coordinate == nil ? 8 : 26)
            title
                .font(fullWidth ? .title3.weight(.semibold) : .body.weight(.semibold))
                .tracking(-0.5)
        }
        .padding(.horizontal, fullWidth ? 17 : 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, minHeight: fullWidth && coordinate != nil ? 132 : 112, maxHeight: .infinity, alignment: .leading)
        .background {
            if let coordinate {
                map(coordinate)
            }
        }
        .background(Color(.secondarySystemBackground))
        .clipShape(.rect(cornerRadius: 19))
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lieu de dégustation")
        .accessibilityValue(Text(verbatim: name))
    }

    private func map(_ coordinate: CLLocationCoordinate2D) -> some View {
        MapSnapshotBackdrop(coordinate: coordinate, fullWidth: fullWidth)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay {
                Rectangle()
                    .fill(.regularMaterial)
                    .mask {
                        if fullWidth {
                            // Only the corner under the name melts into blur, so the
                            // rest of the map and its pin stay sharp.
                            EllipticalGradient(
                                colors: [.black, .black, .clear],
                                center: .bottomLeading,
                                startRadiusFraction: 0,
                                endRadiusFraction: 0.75
                            )
                            .scaleEffect(x: 1, y: 0.55, anchor: .bottomLeading)
                        } else {
                            LinearGradient(
                                colors: [.black, .black, .clear],
                                startPoint: .bottom,
                                endPoint: UnitPoint(x: 0.5, y: 0.45)
                            )
                        }
                    }
            }
    }

    /// The street or place on one line, else its city alone, else the short name
    /// wrapped. The full address stays on the map sheet and in VoiceOver.
    @ViewBuilder private var title: some View {
        if let placeName, !placeName.isEmpty {
            let short = PlaceLabel.short(placeName)
            if let city = PlaceLabel.city(placeName) {
                ViewThatFits(in: .horizontal) {
                    Text(verbatim: short).lineLimit(1)
                    Text(verbatim: city)
                }
            } else {
                Text(verbatim: short)
            }
        } else {
            Text(verbatim: name)
        }
    }

    private var name: String {
        if let placeName, !placeName.isEmpty { return placeName }
        guard let coordinate else { return String(localized: "Ajouter un lieu") }
        return String(format: "%.4f, %.4f", coordinate.latitude, coordinate.longitude)
    }
}

/// Renders a static Apple Maps tile off the main thread via `MKMapSnapshotter`
/// and caches it in memory + disk, eliminating the 150–400 ms main-thread stall
/// of instantiating a live Metal `MKMapView` on every wine sheet open.
private struct MapSnapshotBackdrop: View {
    let coordinate: CLLocationCoordinate2D
    let fullWidth: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @State private var snapshot: (key: String, image: UIImage)?

    private var requestKey: String {
        MapSnapshotCache.key(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            fullWidth: fullWidth,
            dark: colorScheme == .dark
        )
    }

    private var displayed: UIImage? {
        if let snapshot, snapshot.key == requestKey { return snapshot.image }
        return MapSnapshotCache.shared.cachedInMemory(forKey: requestKey)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                if let displayed {
                    Image(uiImage: displayed)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: size.width, height: size.height)
                        .clipped()
                } else {
                    Color(.secondarySystemBackground)
                }
            }
            .task(id: "\(requestKey)-\(Int(size.width.rounded()))x\(Int(size.height.rounded()))") {
                guard size.width > 1, size.height > 1 else { return }
                let key = requestKey
                if let hit = MapSnapshotCache.shared.cachedInMemory(forKey: key) {
                    snapshot = (key, hit)
                    return
                }
                let image = await MapSnapshotCache.shared.snapshot(
                    forKey: key,
                    coordinate: coordinate,
                    size: size,
                    dark: colorScheme == .dark,
                    scale: displayScale
                )
                guard !Task.isCancelled, let image else { return }
                snapshot = (key, image)
            }
        }
    }
}

private final class MapSnapshotCache: @unchecked Sendable {
    static let shared = MapSnapshotCache()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 40
        cache.totalCostLimit = 16 * 1024 * 1024
        return cache
    }()

    private static var folder: URL {
        SnapshotCaches.folder.appending(path: "map-snapshots", directoryHint: .isDirectory)
    }

    private init() {}

    static func key(latitude: Double, longitude: Double, fullWidth: Bool, dark: Bool) -> String {
        let lat = String(format: "%.4f", latitude)
        let lon = String(format: "%.4f", longitude)
        // v3: the red place.fill marker; tiles drawn with an older marker are ignored.
        return "v5_\(lat)_\(lon)_\(fullWidth ? "w" : "h")_\(dark ? "d" : "l")"
    }

    func cachedInMemory(forKey key: String) -> UIImage? {
        memory.object(forKey: key as NSString)
    }

    func snapshot(
        forKey key: String,
        coordinate: CLLocationCoordinate2D,
        size: CGSize,
        dark: Bool,
        scale: CGFloat
    ) async -> UIImage? {
        if let hit = cachedInMemory(forKey: key) { return hit }

        let diskURL = Self.folder.appending(path: "\(key).png")
        if let diskImage = await Task.detached(priority: .userInitiated, operation: { () -> UIImage? in
            guard let data = try? Data(contentsOf: diskURL),
                  let raw = UIImage(data: data, scale: scale)
            else { return nil }
            return await raw.byPreparingForDisplay() ?? raw
        }).value {
            storeInMemory(diskImage, forKey: key)
            return diskImage
        }

        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
        )
        options.size = size
        options.scale = scale
        options.pointOfInterestFilter = .excludingAll
        options.traitCollection = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)

        let snapshotter = MKMapSnapshotter(options: options)
        guard let result = try? await snapshotter.start() else { return nil }

        let rendered = await Task.detached(priority: .userInitiated) { () -> UIImage in
            let format = UIGraphicsImageRendererFormat()
            format.scale = scale
            let renderer = UIGraphicsImageRenderer(size: size, format: format)
            let image = renderer.image { _ in
                result.image.draw(at: .zero)
                let point = result.point(for: coordinate)
                Self.drawMarker(at: point)
            }
            return await image.byPreparingForDisplay() ?? image
        }.value

        storeInMemory(rendered, forKey: key)
        Task.detached(priority: .utility) {
            if let data = rendered.pngData() {
                try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
                try? data.write(to: diskURL, options: .atomic)
            }
        }
        return rendered
    }

    private func storeInMemory(_ image: UIImage, forKey key: String) {
        let cost = Int(image.size.width * image.scale * image.size.height * image.scale * 4)
        memory.setObject(image, forKey: key as NSString, cost: cost)
    }

    /// The balloon MapKit's `Marker` draws on the full map, so the tile and the
    /// sheet carry the same pin: a red disc ringed in white, a short tail on the
    /// place, the white mappin glyph inside.
    private static func drawMarker(at point: CGPoint) {
        let radius: CGFloat = 14
        let ring: CGFloat = 2
        let center = CGPoint(x: point.x, y: point.y - radius - ring - 5)
        guard let context = UIGraphicsGetCurrentContext() else { return }

        let balloon = UIBezierPath(
            arcCenter: center, radius: radius + ring,
            startAngle: .pi * 0.62, endAngle: .pi * 0.38, clockwise: true
        )
        balloon.addLine(to: point)
        balloon.close()

        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 1.5), blur: 4, color: UIColor.black.withAlphaComponent(0.3).cgColor)
        UIColor.white.setFill()
        balloon.fill()
        context.restoreGState()

        UIColor.systemRed.setFill()
        UIBezierPath(arcCenter: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()

        let configuration = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        if let glyph = UIImage(systemName: "mappin", withConfiguration: configuration)?
            .withTintColor(.white, renderingMode: .alwaysOriginal) {
            glyph.draw(at: CGPoint(x: center.x - glyph.size.width / 2, y: center.y - glyph.size.height / 2))
        }
    }
}

#Preview("Place") {
    WineLocationMap(placeName: "Margaux, France", latitude: 45.0436, longitude: -0.6731, fullWidth: true, onTap: {})
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
}

#Preview("Street address") {
    WineLocationMap(placeName: "38 Rue de Bellefond, 75009 Paris, France", latitude: 48.8785, longitude: 2.3459, onTap: {})
        .frame(width: 171)
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
}

#Preview("No place") {
    WineLocationMap(placeName: nil, latitude: nil, longitude: nil, onTap: {})
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
}
