import SwiftUI

/// Resolves the local label before either a bottle or a whole rail card is rasterized.
struct HybridBottleStyle<Content: View>: View {
    let style: BottleArtwork.Style
    @ViewBuilder let content: (BottleArtwork.Style) -> Content

    @AppStorage(HybridLabelStore.preferenceKey) private var enabled = false
    @State private var loaded: Loaded?

    private struct Request: Equatable {
        let wineID: String
        let revision: Int
    }

    private struct Loaded {
        let request: Request
        let lookup: HybridLabelStore.CacheLookup
    }

    var body: some View {
        let request = enabled ? style.scan?.wineID.map {
            Request(wineID: $0, revision: HybridLabelStore.changes.revision)
        } : nil
        // Check the in-memory cache synchronously so recycled cells never flash
        // back to the fallback label or re-hash the JPEG on scroll-back.
        let cached = request.flatMap { HybridLabelStore.cached(for: $0.wineID) }
        let effective = cached ?? (loaded?.request == request ? loaded?.lookup : nil)
        content(resolvedStyle(for: effective))
            .task(id: cached == nil ? request : nil) {
                guard let request else {
                    loaded = nil
                    return
                }
                let data = await HybridLabelStore().read(for: request.wineID)
                guard !Task.isCancelled else { return }
                let lookup = HybridLabelStore.remember(data, for: request.wineID)
                loaded = Loaded(request: request, lookup: lookup)
            }
    }

    private func resolvedStyle(for lookup: HybridLabelStore.CacheLookup?) -> BottleArtwork.Style {
        var resolved = style
        // A bottle embedded in a rail receives the already resolved style.
        // Even a missing crop should only be looked up once per card.
        resolved.scan?.wineID = nil
        if case let .hit(crop) = lookup {
            resolved.scan?.labelPhoto = crop.jpeg
            resolved.scan?.labelFingerprint = crop.fingerprint
        }
        return resolved
    }
}
