import PhotosUI
import SwiftUI

enum TabSelection: Int, CaseIterable, Identifiable {
    case home, cellar, wines, scan
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .home: String(localized: "Accueil")
        case .cellar: String(localized: "Cave")
        case .wines: String(localized: "Vins")
        case .scan: String(localized: "Ajouter")
        }
    }
}

struct ContentView: View {
    /// A pending invitation from a universal link, presented once the app is ready.
    @Binding var joinRequest: HouseholdJoinRequest?

    @State private var selectedTab: TabSelection = .home
    /// The last real content tab, handed straight back when the scan tab is tapped.
    @State private var lastContentTab: TabSelection = .home
    @State private var showAddSheet = false
    @State private var pendingSource: AddWineSource?
    /// Typed on the add sheet: sent alone, or carried by the photo chosen there.
    @State private var addDescription = ""
    @State private var scanStart: ScanStart?
    @State private var bottleScan: BottleScanStart?
    /// The one cellar the cave tab shows, if any.
    @State private var shownCellar: CellarSummary?
    /// The cellar the add sheet was opened from, for every way of adding it offers.
    @State private var scanCellar: ScanCellar?
    @State private var severalBottlesPaywall = false
    @Environment(SubscriptionStore.self) private var subscriptions
    @State private var showPhotoPicker = false
    @State private var pickedPhoto: PhotosPickerItem?
    // A visit starts on tab selection, never on a detail sheet's dismissal.
    @State private var cellarRefreshTrigger: UUID?
    @State private var wineListRefreshTrigger = UUID()
    @State private var requestedCellarMode: CellarDisplayMode?
    @State private var showTastings = false
    @State private var showFavorites = false
    @State private var showRecommended = false
    @State private var searchPresenter = SearchPresenter()

    /// The trailing "Scanner" entry must stay detached from the content tabs.
    /// iOS 26 separates the `.search` role; iOS 27 folded `.search` back into the
    /// main tab row and introduced `.prominent` for a trailing-separated tab.
    /// Pick the role that detaches on the running OS, guarding `.prominent`
    /// behind the SDK that defines it (Swift 6.4 / Xcode 27) so the app still
    /// builds with Xcode 26.
    private var scanTabRole: TabRole {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) {
            return .prominent
        }
        #endif
        return .search
    }

    /// Keys the scanner cover, so each opening starts from what was chosen.
    private struct ScanStart: Identifiable {
        let id = UUID()
        let start: ScanView.Start
        /// Goes with every photo read in this scanner.
        var description: String?
        /// Carried here, not read from the view's state: only the cover would read it, and
        /// SwiftUI then hands it the value from before the add sheet opened.
        var cellar: ScanCellar?
    }

    /// The same for a photo of several bottles.
    private struct BottleScanStart: Identifiable {
        let id = UUID()
        var cellar: CellarSummary?
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab(value: .home) {
                DashboardView(
                    selectedTab: $selectedTab, showFavorites: $showFavorites,
                    showTastings: $showTastings, requestedCellarMode: $requestedCellarMode
                )
            } label: {
                tabLabel(for: .home)
            }
            .accessibilityIdentifier("tab-home")
            Tab(value: .cellar) {
                CellarView(
                    requestedCellarMode: $requestedCellarMode,
                    refreshTrigger: cellarRefreshTrigger,
                    onCellarShown: { shownCellar = $0 },
                    onScan: { openAddSheet(for: ScanCellar(cellar: $0, isMeantForIt: true)) }
                )
            } label: {
                tabLabel(for: .cellar)
            }
            .accessibilityIdentifier("tab-cellar")
            Tab(value: .wines) {
                WineListView(
                    showFavorites: $showFavorites,
                    showRecommended: $showRecommended,
                    showTastings: $showTastings,
                    refreshTrigger: wineListRefreshTrigger
                )
            } label: {
                tabLabel(for: .wines)
            }
            .accessibilityIdentifier("tab-wines")
            Tab(value: .scan, role: scanTabRole) {
                Color.clear
            } label: {
                tabLabel(for: .scan)
            }
            .accessibilityIdentifier("tab-scan")
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .onChange(of: selectedTab) { _, newValue in
            // The scan tab is a button, not a destination: it opens the add
            // sheet (the camera, and the photos the camera alone would not
            // reach) and hands the selection straight back, so the tab bar
            // never shows a selected "Scanner" with nothing behind it.
            if newValue == .scan {
                selectedTab = lastContentTab
                // From the cave, the bottle goes in the cellar on screen.
                openAddSheet(for: lastContentTab == .cellar ? shownCellar.map { ScanCellar(cellar: $0) } : nil)
            } else {
                lastContentTab = newValue
                if newValue != .cellar {
                    cellarRefreshTrigger = nil
                } else if cellarRefreshTrigger == nil {
                    // A scan that opened the cave already supplied its own trigger.
                    cellarRefreshTrigger = UUID()
                }
            }
        }
        .sheet(isPresented: $showAddSheet, onDismiss: actOnPendingSource) {
            AddWineSheet(
                description: $addDescription,
                onCamera: { choose(.camera) },
                onSeveral: { choose(.several) },
                onAllPhotos: { choose(.library) },
                onPickedPhoto: { choose(.photo($0, coordinate: $1)) },
                onText: { choose(.text($0)) }
            )
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickedPhoto, matching: .images)
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            pickedPhoto = nil
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self) else { return }
                scanStart = ScanStart(start: .photo(data, coordinate: nil), description: typedDescription, cellar: scanCellar)
            }
        }
        .environment(searchPresenter)
        .fullScreenCover(isPresented: $searchPresenter.isPresented) {
            SearchView()
        }
        .fullScreenCover(item: $scanStart) { boxed in
            ScanView(start: boxed.start, description: boxed.description, cellar: boxed.cellar) { result in
                scanStart = nil
                switch result {
                case .addedToCellar:
                    requestedCellarMode = .cave
                    selectedTab = .cellar
                    cellarRefreshTrigger = UUID()
                case .addedToFavorites:
                    selectedTab = .wines
                    showFavorites = true
                case .addedToRecommendations:
                    selectedTab = .wines
                    showRecommended = true
                case .added:
                    selectedTab = .wines
                }
            }
        }
        .fullScreenCover(item: $bottleScan) { boxed in
            BottleScanScreen(cellar: boxed.cellar) { added in
                bottleScan = nil
                if added {
                    requestedCellarMode = .cave
                    selectedTab = .cellar
                    cellarRefreshTrigger = UUID()
                }
            }
        }
        .sheet(isPresented: $severalBottlesPaywall) {
            PremiumSheet(trigger: .severalBottles)
        }
        .sheet(item: $joinRequest) { request in
            JoinHouseholdSheet(code: request.code) {
                // The guest now shares the cave: refresh both the grid and the wine
                // list so the joined household's bottles appear without a manual
                // reload (the list and search now span the shared cellar too).
                if lastContentTab == .cellar { cellarRefreshTrigger = UUID() }
                wineListRefreshTrigger = UUID()
            }
        }
    }

    /// Tab bar label with a pinned Dynamic Type size, so the symbols keep a
    /// fixed size whatever the user's text size setting. Every tab uses a custom
    /// wine-themed SF Symbol, always in its filled form.
    @ViewBuilder
    private func tabLabel(for tab: TabSelection) -> some View {
        Group {
            switch tab {
            case .home:
                Label(tab.label, image: "tab.home.fill")
            case .cellar:
                Label(tab.label, image: "tab.cellar.fill")
            case .wines:
                Label(tab.label, image: "tab.wines.fill")
            case .scan:
                Label(tab.label, image: "tab.add.fill")
            }
        }
        .dynamicTypeSize(.large)
    }

    private func openAddSheet(for cellar: ScanCellar?) {
        // Looking at a cellar without a plan: adding a bottle is the wall's offer.
        guard !subscriptions.isBrowsing else {
            subscriptions.stopBrowsing()
            return
        }
        scanCellar = cellar
        addDescription = ""
        showAddSheet = true
    }

    private func choose(_ source: AddWineSource) {
        pendingSource = source
        showAddSheet = false
    }

    /// The sheet is gone: open what it chose.
    private func actOnPendingSource() {
        guard let source = pendingSource else { return }
        pendingSource = nil
        switch source {
        case .camera:
            scanStart = ScanStart(start: .camera, description: typedDescription, cellar: scanCellar)
        case let .photo(data, coordinate):
            scanStart = ScanStart(start: .photo(data, coordinate: coordinate), description: typedDescription, cellar: scanCellar)
        case .several:
            // Premium only. While the plan is still unknown the server decides,
            // and its refusal opens the same paywall from the scanner.
            if subscriptions.isPremium == false {
                severalBottlesPaywall = true
            } else {
                bottleScan = BottleScanStart(cellar: scanCellar?.cellar)
            }
        case .library:
            showPhotoPicker = true
        case let .text(text):
            scanStart = ScanStart(start: .text(text), cellar: scanCellar)
        }
    }

    /// What was typed on the add sheet, if anything, to send with the photo.
    private var typedDescription: String? {
        let text = addDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

#Preview {
    ContentView(joinRequest: .constant(nil))
        .environment(SubscriptionStore())
}
