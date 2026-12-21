import StoreKit
import SwiftUI

/// The wall in front of the app while the account holds no plan. Whether it offers the free
/// month or the plans as they are is the App Store's answer (the Apple ID may still start the
/// introductory offer, or not), never a guess kept in the app. Buying through it is the same
/// path as anywhere else: the server grants Premium, and the app opens.
struct SubscriptionWallScreen: View {
    /// An invitation opened while the wall stands: joining a subscribed household lifts it.
    @Binding var joinRequest: HouseholdJoinRequest?
    /// False while the launch curtain still covers the wall.
    var isRevealed = true

    @Environment(SubscriptionStore.self) private var store
    @State private var kind: SubscriptionWallPage.Kind?
    @State private var destination: Destination?

    private enum Destination: String, Identifiable {
        case account, export
        var id: String { rawValue }
    }

    var body: some View {
        SubscriptionWallPage(
            kind: kind,
            offers: store.offers,
            savings: store.yearlySavings,
            keepsCellar: store.hasHeldPlan,
            isRevealed: isRevealed,
            isLoading: store.isLoading || kind == nil,
            isPurchasing: store.isPurchasing,
            onAction: act
        )
        .sheet(item: $destination) { destination in
            NavigationStack {
                switch destination {
                case .account: ProfileSettingsView()
                case .export: ImportExportSettingsView(allowsImport: false)
                }
            }
        }
        .sheet(item: $joinRequest) { request in
            JoinHouseholdSheet(code: request.code) { Task { await store.refresh() } }
        }
        .alert(
            "Achat impossible",
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
        .task {
            if store.products.isEmpty { await store.refresh() }
            kind = await store.canStartTrial() ? .trial : .lapsed
        }
        .task(id: store.products.map(\.id)) {
            guard !store.products.isEmpty else { return }
            kind = await store.canStartTrial() ? .trial : .lapsed
        }
        .onAppear { track(.paywallShown(trigger: "wall")) }
    }

    private func act(_ action: SubscriptionWallPage.Action) {
        switch action {
        case .buy(let id):
            guard let product = store.products.first(where: { $0.id == id }) else { return }
            Task { await store.purchase(product) }
        case .restore: Task { await store.restore() }
        case .retry: Task { await store.refresh() }
        case .browse: store.browse()
        case .export: destination = .export
        case .account: destination = .account
        }
    }
}
