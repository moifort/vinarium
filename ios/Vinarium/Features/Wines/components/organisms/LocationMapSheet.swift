import MapKit
import SwiftUI

/// The tasting place on a live map, as Photos shows where a picture was taken:
/// pinch to zoom out and see the place in the world, "Ajuster" to change it.
struct LocationMapSheet: View {
    let latitude: Double
    let longitude: Double
    let placeName: String?
    var canAdjust = true
    let onAdjust: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var position: MapCameraPosition = .automatic

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    private var pinRegion: MKCoordinateRegion {
        MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
        )
    }

    private var title: String {
        if let placeName, !placeName.isEmpty { return placeName }
        return String(format: "%.4f, %.4f", latitude, longitude)
    }

    var body: some View {
        NavigationStack {
            Map(position: $position) {
                Marker(title, image: "place.fill", coordinate: coordinate)
                    .tint(.red)
            }
            .mapControls {
                MapCompass()
                MapScaleView()
            }
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .bottomTrailing) {
                Button {
                    withAnimation(.smooth) { position = .region(pinRegion) }
                } label: {
                    Image(systemName: "location.fill")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(Text("Recentrer"))
                .padding(16)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(Text("Fermer"))
                }
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("Lieu de dégustation")
                            .font(.subheadline.weight(.semibold))
                        Text(verbatim: title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                }
                if canAdjust {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Ajuster", action: onAdjust)
                            .accessibilityIdentifier("location-map-adjust")
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        }
        .onAppear { position = .region(pinRegion) }
    }
}

#Preview("Place") {
    Color.clear.sheet(isPresented: .constant(true)) {
        LocationMapSheet(latitude: 45.0436, longitude: -0.6731, placeName: "Margaux, France", onAdjust: {})
    }
}

#Preview("Read only, coordinates") {
    Color.clear.sheet(isPresented: .constant(true)) {
        LocationMapSheet(latitude: 44.84, longitude: -0.58, placeName: nil, canAdjust: false, onAdjust: {})
    }
}
