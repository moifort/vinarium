#if DEBUG
import SwiftUI

/// Every state of the scan of several bottles, opened from the debug gallery
/// (`-debugScreen bottleScan<State>`); `bottleScanFlow` runs the whole flow on fixtures.
struct DebugBottleScan: View {
    let name: String

    /// The preview client, reading a shelf that holds wine cases.
    private var caseClient: BottleScanClient {
        var client = BottleScanClient.preview
        client.detect = { _ in DetectedWine.withCases }
        return client
    }

    var body: some View {
        if name == "bottleScanFlow" {
            BottleScanScreen(client: .preview, onFinished: { _ in })
        } else if name == "bottleScanCaseFlow" {
            BottleScanScreen(client: caseClient, onFinished: { _ in })
        } else {
            NavigationStack { page }
        }
    }

    @ViewBuilder
    private var page: some View {
        switch name {
        case "bottleScanCases":
            BottleChecklistPage(wines: DetectedWine.withCases, kept: [0, 1, 2, 3], onAction: { _ in })
        case "bottleScanDropped":
            BottleChecklistPage(wines: DetectedWine.mixed, kept: [1, 2, 4], onAction: { _ in })
        case "bottleScanUnreadable":
            BottleChecklistPage(wines: DetectedWine.shelf, kept: [0, 1, 2, 3], onAction: { _ in })
        case "bottleScanNoneRead":
            BottleChecklistPage(wines: DetectedWine.unreadable, kept: [], onAction: { _ in })
        case "bottleScanTooMany":
            BottleChecklistPage(wines: DetectedWine.longNames, kept: [0, 1, 2], onAction: { _ in })
        case "bottleScanCorrect":
            BottleCorrectionPage(wine: DetectedWine.mixed[0], isKept: true, onAction: { _ in })
        case "bottleScanCorrectSpirit":
            BottleCorrectionPage(wine: DetectedWine.mixed[1], isKept: true, onAction: { _ in })
        case "bottleScanIdentify":
            BottleCorrectionPage(wine: DetectedWine.unreadable[0], isKept: false, onAction: { _ in })
        case "bottleScanReading":
            BottleScanWaitPage(title: "Lecture des étiquettes", looks: [], onClose: {})
        case "bottleScanAdding":
            BottleScanWaitPage(title: "Ajout en cours", looks: DetectedWine.mixed.map(\.look))
        case "bottleScanNoLabel":
            BottleScanFailurePage(reason: .noLabel, onAction: { _ in })
        case "bottleScanUnread":
            BottleScanFailurePage(reason: .unread, onAction: { _ in })
        case "bottleScanPlace":
            placement(.preview, cellarId: nil)
        case "bottleScanPlaceLarge":
            placement(.previewLarge, cellarId: nil)
        case "bottleScanPlaceOpen":
            placement(.open(name: "Placard"), cellarId: "placard")
        case "bottleScanPlaceFull":
            placement(.slots([["A1"]], free: [], selected: nil), cellarId: nil)
        case "bottleScanDone":
            BottleScanDonePage(wines: PlacedWine.mixed, onDone: {})
        default:
            BottleChecklistPage(wines: DetectedWine.mixed, kept: [0, 1, 2, 3, 4], onAction: { _ in })
        }
    }

    private func placement(_ cellar: BottlePlacementPage.Cellar, cellarId: String?) -> some View {
        BottlePlacementPage(
            bottle: .preview, number: 2, total: 7, cellar: cellar, cellars: CellarSummary.withCupboard,
            cellarId: cellarId, canGoBack: true, onAction: { _ in }
        )
    }
}

#Preview {
    DebugBottleScan(name: "bottleScanFlow")
}
#endif
