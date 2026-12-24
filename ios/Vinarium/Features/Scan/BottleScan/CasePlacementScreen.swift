import SwiftUI

/// The bottles of one wine case, placed one after another, then where each went.
struct CasePlacementScreen: View {
    /// The cellar the scan was opened from: without slots, the case goes there unasked.
    let cellar: CellarSummary?
    /// Called once the reader is done; whether a bottle went to a cellar.
    let onFinished: (_ isPlaced: Bool) -> Void

    @State private var viewModel: BottlePlacementViewModel
    @State private var isGoingStraight: Bool

    init(
        bottles: [BottleToPlace], cellar: CellarSummary?, cellarId: String? = nil,
        client: BottleScanClient = .live, onFinished: @escaping (_ isPlaced: Bool) -> Void
    ) {
        self.cellar = cellar
        self.onFinished = onFinished
        // Nil is the primary cellar, so a cellar given never falls back on the remembered one.
        let shown = if let cellarId { cellarId } else if let cellar { cellar.placementID } else { CellarSelection.stored() }
        _viewModel = State(initialValue: BottlePlacementViewModel(bottles: bottles, cellarId: shown, client: client))
        _isGoingStraight = State(initialValue: cellar?.isOpen == true)
    }

    var body: some View {
        if viewModel.isFinished {
            BottleScanDonePage(wines: viewModel.placedWines) { onFinished(!viewModel.placements.isEmpty) }
        } else if let cellar, isGoingStraight {
            LoadingStateView(label: "Rangement dans \(cellar.displayName)…")
                .task {
                    await viewModel.placeAll(inOpen: cellar)
                    // A bottle refused is left on screen, to place by hand.
                    isGoingStraight = false
                }
        } else {
            BottlePlacementScreen(viewModel: viewModel)
        }
    }
}

#Preview {
    NavigationStack {
        CasePlacementScreen(bottles: [.preview], cellar: nil, client: .preview, onFinished: { _ in })
    }
}
