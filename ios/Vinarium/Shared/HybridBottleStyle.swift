import CryptoKit
import SwiftUI

/// Resolves the local label before either a bottle or a whole rail card is rasterized.
struct HybridBottleStyle<Content: View>: View {
    let style: BottleArtwork.Style
    @ViewBuilder let content: (BottleArtwork.Style) -> Content

    @AppStorage(HybridLabelStore.preferenceKey) private var enabled = false
    @State private var loaded: Crop?

    private struct Request: Equatable {
        let wineID: String
        let revision: Int
    }

    private struct Crop {
        let request: Request
        let jpeg: Data
        let fingerprint: Data
    }

    var body: some View {
        let request = enabled ? style.scan?.wineID.map {
            Request(wineID: $0, revision: HybridLabelStore.changes.revision)
        } : nil
        content(resolvedStyle(for: request))
            .task(id: request) {
                guard let request else {
                    loaded = nil
                    return
                }
                let data = await HybridLabelStore().read(for: request.wineID)
                guard !Task.isCancelled else { return }
                loaded = data.map { Crop(request: request, jpeg: $0, fingerprint: Data(SHA256.hash(data: $0))) }
            }
    }

    private func resolvedStyle(for request: Request?) -> BottleArtwork.Style {
        var resolved = style
        // A bottle embedded in a rail receives the already resolved style.
        // Even a missing crop should only be looked up once per card.
        resolved.scan?.wineID = nil
        if let loaded, loaded.request == request {
            resolved.scan?.labelPhoto = loaded.jpeg
            resolved.scan?.labelFingerprint = loaded.fingerprint
        }
        return resolved
    }
}
