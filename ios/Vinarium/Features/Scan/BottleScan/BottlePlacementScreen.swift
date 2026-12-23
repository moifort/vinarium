import SwiftUI

/// The bottles of the batch, one after another, each on the cellar's free slots.
struct BottlePlacementScreen: View {
    @Bindable var viewModel: BottlePlacementViewModel

    @State private var confirmsFinish = false

    private var cellar: BottlePlacementPage.Cellar {
        guard let plan = viewModel.plan else { return viewModel.loadFailed ? .failed : .loading }
        if plan.isOpen { return .open(name: viewModel.shownCellar?.displayName ?? "") }
        return .slots(plan.slots, free: viewModel.free, selected: viewModel.selected)
    }

    var body: some View {
        Group {
            if let bottle = viewModel.current {
                BottlePlacementPage(
                    bottle: bottle,
                    number: viewModel.index + 1,
                    total: viewModel.bottles.count,
                    cellar: cellar,
                    cellars: viewModel.plan?.cellars ?? [],
                    cellarId: viewModel.cellarId,
                    isPlaced: viewModel.currentPlacement != nil,
                    canGoBack: viewModel.canGoBack,
                    isPlacing: viewModel.isPlacing
                ) { action in
                    switch action {
                    case let .select(slot): viewModel.select(slot)
                    case let .cellar(id): Task { await viewModel.show(cellar: id) }
                    case .place: Task { await viewModel.place() }
                    case .later: viewModel.skip()
                    case .back: Task { await viewModel.back() }
                    case .retry: Task { await viewModel.load() }
                    case .finish: confirmsFinish = true
                    }
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: viewModel.index)
        .task { await viewModel.load() }
        .alert("Terminer le rangement ?", isPresented: $confirmsFinish) {
            Button("Terminer") { viewModel.finish() }
            Button("Continuer le rangement", role: .cancel) {}
        } message: {
            Text("Les autres bouteilles pourront être rangées plus tard.")
        }
        .alert("Rangement impossible", isPresented: $viewModel.placeFailed) {
            Button("Réessayer") { Task { await viewModel.place() } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("La bouteille n'a pas changé de place.")
        }
    }
}

#Preview {
    NavigationStack {
        BottlePlacementScreen(viewModel: BottlePlacementViewModel(
            bottles: [.preview], cellarId: nil, client: .preview, onFinished: {}
        ))
    }
}
