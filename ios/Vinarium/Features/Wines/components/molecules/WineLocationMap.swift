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
        if canEdit {
            Button(action: onTap) { tile }
                .buttonStyle(.plain)
                .accessibilityIdentifier(coordinate == nil ? "wine-detail-add-location" : "wine-detail-location")
        } else {
            tile.accessibilityIdentifier("wine-detail-location")
        }
    }

    private var tile: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if coordinate == nil {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.title3)
                        .foregroundStyle(Color.wineInk)
                }
                Spacer(minLength: 0)
                if canEdit {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 23, height: 23)
                        .background(.regularMaterial, in: .circle)
                        .accessibilityHidden(true)
                }
            }
            Spacer(minLength: coordinate == nil ? 8 : 26)
            Text(verbatim: name)
                .font(fullWidth ? .title3.weight(.semibold) : .body.weight(.semibold))
                .tracking(-0.5)
            Text("Lieu de dégustation")
                .font(.footnote)
                .foregroundStyle(.secondary)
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
        .accessibilityElement(children: .combine)
    }

    private func map(_ coordinate: CLLocationCoordinate2D) -> some View {
        Map(position: .constant(.region(MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
        ))), interactionModes: []) {
            Marker("", coordinate: coordinate)
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .overlay {
            Rectangle()
                .fill(.regularMaterial)
                .mask {
                    LinearGradient(
                        colors: [.black, .black, .clear],
                        startPoint: fullWidth ? .leading : .bottom,
                        endPoint: fullWidth ? .center : UnitPoint(x: 0.5, y: 0.45)
                    )
                }
        }
    }

    private var name: String {
        if let placeName, !placeName.isEmpty { return placeName }
        guard let coordinate else { return String(localized: "Ajouter un lieu") }
        return String(format: "%.4f, %.4f", coordinate.latitude, coordinate.longitude)
    }
}

#Preview("Place") {
    WineLocationMap(placeName: "Margaux, France", latitude: 45.0436, longitude: -0.6731, fullWidth: true, onTap: {})
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
}

#Preview("No place") {
    WineLocationMap(placeName: nil, latitude: nil, longitude: nil, onTap: {})
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
}
