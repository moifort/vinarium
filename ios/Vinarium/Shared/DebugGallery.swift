#if DEBUG
import SwiftUI

/// A DEBUG-only list of screens that are hard to reach in a live session,
/// shown instead of the app when it is launched with `-debugGallery`. It lets
/// a screen be displayed on a simulator with no signed-in account, e.g. from
/// `xcrun simctl launch booted com.polyforms.vinarium.app -debugGallery`.
/// `-debugScreen <name>` opens one entry directly, so a capture needs no tap.
struct DebugGallery: View {
    @State private var paywallTrigger: PremiumTrigger?
    @State private var rebuyWine: RebuyWine?
    @State private var cellarSetup: DashboardCellar.Setup?
    @State private var feedbackShown = false
    @State private var journalShown = false

    /// The appearance asked with `-debugAppearance dark|light`; the system's otherwise.
    static var appearance: ColorScheme? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-debugAppearance"), index + 1 < arguments.count else { return nil }
        return switch arguments[index + 1] {
        case "dark": .dark
        case "light": .light
        default: nil
        }
    }

    /// The value following `-debugScreen` on the launch arguments, if any.
    private static var directScreen: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-debugScreen"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    var body: some View {
        switch Self.directScreen {
        case "login":
            LoginView()
        case "welcome":
            WelcomePage(onNext: {})
        case "adminHome":
            NavigationStack { AdminDashboard() }
        case "adminSheet":
            NavigationStack { AdminDashboard(adminShown: true) }
        case "adminSheetFirstMonth":
            NavigationStack { AdminDashboard(adminShown: true, metrics: .previewFirstMonth) }
        case "adminSheetBeforeRefresh":
            NavigationStack { AdminDashboard(adminShown: true, metrics: .previewBeforeRefresh) }
        case "wines":
            NavigationStack { WinesPage(showcase: .preview, onAction: { _ in }) }
                .environment(SearchPresenter())
        case "winesBeer":
            NavigationStack { WinesPage(showcase: .previewBeer, onAction: { _ in }) }
                .environment(SearchPresenter())
        case "winesSpirits":
            NavigationStack { WinesPage(showcase: .previewSpirits, onAction: { _ in }) }
                .environment(SearchPresenter())
        case "winesEverything":
            NavigationStack { WinesPage(showcase: .previewEverything, onAction: { _ in }) }
                .environment(SearchPresenter())
        case "winesStyles":
            NavigationStack { WinesPage(showcase: .previewStyles, onAction: { _ in }) }
                .environment(SearchPresenter())
        case "winesEmpty":
            NavigationStack { WinesPage(showcase: WinesShowcase(), onAction: { _ in }) }
                .environment(SearchPresenter())
        case "wineList":
            NavigationStack { wineList }
        case "cellar":
            DebugCellarHost()
        case "cellarRefresh":
            DebugCellarRefresh()
        case "cellarReturn":
            DebugCellarReturn()
        case "journal":
            DebugCupboard(screen: .cupboardJournal)
        case "dashboard":
            NavigationStack { producerDashboard }
        case "dashboardRebuy":
            let offers = DashboardPage.Content.sampleOffers
            ScrollView {
                HomeRebuySection(wines: DashboardPage.Content.rebuySample, offers: offers, onOpen: { rebuyWine = $0 })
            }
            .sheet(item: $rebuyWine) { wine in
                RebuySheet(wine: wine, offer: offers[wine.id])
            }
        case "dashboardSingle":
            NavigationStack { DashboardPage(content: .singleCellar) }
        case "dashboardRack":
            NavigationStack { DashboardPage(content: .cellarRack) }
        case "dashboardUnconfigured":
            NavigationStack {
                DashboardPage(content: .unconfiguredCellar, onConfigureCellar: { cellarSetup = $0 })
            }
            .sheet(item: $cellarSetup, content: DashboardView.setupSheet)
        case "dashboardLarge":
            NavigationStack { DashboardPage(content: .largeCellar) }
        case "dashboardDeep":
            NavigationStack { DashboardPage(content: .deepCellar) }
        case "dashboardCellars":
            NavigationStack { DashboardPage(content: .mixedCellars) }
        case "dashboardSpirits":
            NavigationStack { DashboardPage(content: .withSpirits) }
        case "drawnBottles":
            DebugScannedBottles(gallery: .detailed)
        case "scannedBottles":
            DebugScannedBottles()
        case "otherDrinks":
            DebugScannedBottles(gallery: .others)
        case "beerBottles":
            DebugScannedBottles(gallery: .beers)
        case "spiritBottles":
            DebugScannedBottles(gallery: .spirits)
        case "longNamedBottles":
            DebugScannedBottles(gallery: .longNames)
        case "unseenBottles":
            DebugScannedBottles(gallery: .unseenBottles)
        case "bottleLabels":
            DebugBottleLabels()
        case "labelMatch":
            DebugLabelMatch()
        case let name? where name.hasPrefix("bottleScan"):
            DebugBottleScan(name: name)
        case "bottleMove":
            Color(.systemBackground)
                .sheet(isPresented: .constant(true)) {
                    BottleMovePage(
                        purpose: .place(wine: SlotChoice.previews[0].bottle!, position: "A01", isHere: true),
                        choices: SlotChoice.previews, cellarName: "Cave du bas",
                        mover: ErrorPresenter(), onClose: {}, onConfirm: { _ in }
                    )
                }
        case "addWineSheet":
            Color(.systemGroupedBackground)
                .sheet(isPresented: .constant(true)) { AddWineSheet(description: .constant(""), showsCameraTiles: true) }
        case "dashboardEmpty":
            NavigationStack { DashboardPage(content: .empty) }
        case "settings":
            SettingsHomeView(cellarCount: 2, sharedWithCount: 1)
                .environment(AuthSession())
                .environment(SubscriptionStore())
        case "settingsSingle":
            SettingsHomeView(cellarCount: 1, sharedWithCount: 0)
                .environment(AuthSession())
                .environment(subscriberStore)
        case "wallTrial":
            SubscriptionWallPage(kind: .trial, offers: PremiumOffer.preview, savings: 0.42, onAction: { _ in })
        case "wallLapsed":
            SubscriptionWallPage(kind: .lapsed, offers: PremiumOffer.preview, savings: 0.42, onAction: { _ in })
        case "premiumPage":
            NavigationStack { PremiumView(trigger: .discover) }
                .environment(SubscriptionStore())
        case "wineDetail":
            WinePageHost(content: Self.completeWine)
        case "wineDetailActions":
            WinePageHost(content: Self.makeWine(missingDetails: true))
        case "wineDetailPrice":
            WinePageHost(content: Self.pricedWine())
        case "wineDetailPriceGift":
            WinePageHost(content: Self.pricedWine(giver: true))
        case "wineDetailUnplaced":
            WinePageHost(content: Self.pricedWine(giver: true, placed: false))
        case "wineDetailBare":
            WinePageHost(content: Self.bareWine)
        case "wineDetailPriceDown":
            WinePageHost(content: Self.pricedWine(.sample(from: 58, to: 49)))
        case "wineDetailPriceLaunch":
            WinePageHost(content: Self.pricedWine(.sample(from: 95, to: 118, months: 1)))
        case "wineDetailShared":
            WinePageHost(content: Self.sharedWine)
        case "wineDetailSharedUnplaced":
            WinePageHost(content: Self.shared(Self.bareWine))
        case "wineDetailFull":
            WinePageHost(content: Self.fullWine)
        case "wineDetailOpening":
            WinePageHost(content: Self.completeWine, opening: Self.completeWineOpening)
        case "wineDetailSolo":
            WinePageHost(content: Self.makeTastedWine(contacts: []))
        case "wineDetailOut":
            WinePageHost(content: Self.tastedWine)
        case "wineDetailGiven":
            WinePageHost(content: Self.makeTastedWine(contacts: [], recipient: "Paul"))
        case "wineDetailFavorite":
            WinePageHost(content: Self.makeTastedWine(contacts: [], favoriteOnly: true))
        case "wineDetailUnrated":
            WinePageHost(content: Self.makeWine(missingDetails: false, rating: nil))
        case "wineDetailCellars":
            WinePageHost(content: Self.makeWine(missingDetails: false, stock: .cellars))
        case "wineDetailReserve":
            WinePageHost(content: Self.makeWine(missingDetails: false, stock: .reserve))
        case "wineDetailCrowded":
            WinePageHost(content: Self.makeWine(missingDetails: false, stock: .crowded))
        case "wineDetailCrowdedReserve":
            WinePageHost(content: Self.makeWine(missingDetails: false, stock: .crowdedReserve))
        case "wineDetailForeign":
            WinePageHost(content: Self.foreignWine)
        case "scanReview":
            scanReview(.preview)
        case "scanReviewLocated":
            scanReview(.preview, location: ScanReviewDraft.previewTasted.location)
        case "scanReviewTasted":
            scanReview(.preview, draft: .previewTasted)
        case "scanReviewCase":
            scanReview(.previewCase)
        case "scanReviewCaseUnknown":
            scanReview(.previewCaseUnknown)
        case "scanReviewBeer":
            scanReview(.previewBeer)
        case "scanAnalyzing":
            Color(.systemBackground)
                .ignoresSafeArea()
                .sheet(isPresented: .constant(true)) { ScanAnalyzingPage() }
        case "consumptionSheet":
            NoteSheetHost(sheet: .consumption)
        case "recommendationSheet":
            NoteSheetHost(sheet: .recommendation)
        case "giftSheet":
            Color(.systemBackground).sheet(isPresented: .constant(true)) { GiftSheet { _, _ in } }
        case "wineEdit":
            NavigationStack { WineEditForm(initial: .preview, onSave: { _ in }, onCancel: {}) }
        case "profile":
            NavigationStack { ProfileSettingsView() }
                .environment(AuthSession())
        case "wineDetailCupboard":
            WinePageHost(content: Self.cupboardWine(inTwoCellars: false))
        case "wineDetailCupboardTwo":
            WinePageHost(content: Self.cupboardWine(inTwoCellars: true))
        default:
            if let screen = Self.directScreen.flatMap(DebugCupboard.Screen.init) {
                DebugCupboard(screen: screen)
            } else {
                gallery
            }
        }
    }

    /// A subscriber's account, as the launch query would hand it over.
    private var subscriberStore: SubscriptionStore {
        let store = SubscriptionStore()
        store.adopt(
            entitlement: EntitlementState(plan: .premium, appAccountToken: nil, productId: nil, expiresOn: nil)
        )
        return store
    }

    private var gallery: some View {
        NavigationStack {
            List {
                Section("Abonnement") {
                    Button("Paywall, découverte") { paywallTrigger = .discover }
                    Button("Paywall, scans épuisés") { paywallTrigger = .scanAllowanceSpent }
                }
                Section("Listes") {
                    NavigationLink("Liste des vins, domaines en surtitre") {
                        wineList
                    }
                    NavigationLink("Cave, domaines en surtitre") {
                        DebugCellarHost()
                    }
                    NavigationLink("Journal, domaines en surtitre") {
                        DebugCupboard(screen: .cupboardJournal)
                    }
                    NavigationLink("Accueil, journal avec domaines") {
                        producerDashboard
                    }
                }
                Section("Chargement") {
                    NavigationLink("Rideau d'ouverture") {
                        LaunchCurtain(revealing: false)
                            .toolbarVisibility(.hidden, for: .navigationBar)
                    }
                    NavigationLink("Logo (login, onboarding)") {
                        BrandLogo()
                    }
                    NavigationLink("Spinner système (tout le reste)") {
                        LoadingStateView()
                    }
                    NavigationLink("Liste en cache") {
                        cachedList
                    }
                    NavigationLink("Liste, page suivante") {
                        paginatedList
                    }
                    NavigationLink("Accueil en cache") {
                        cachedDashboard
                    }
                    NavigationLink("Cave en cache") {
                        cachedCellar
                    }
                }
                Section("Admin") {
                    NavigationLink("Accueil, compte admin") {
                        AdminDashboard()
                    }
                    NavigationLink("Admin, premier mois facturé") {
                        AdminDashboard(adminShown: true, metrics: .previewFirstMonth)
                    }
                    NavigationLink("Admin, avant le premier rafraîchissement") {
                        AdminDashboard(adminShown: true, metrics: .previewBeforeRefresh)
                    }
                }
                Section("Fiche vin") {
                    NavigationLink("Fiche en cave") { WineDetailPage(content: .preview) }
                    NavigationLink("Feuille de consommation") { NoteSheetHost(sheet: .consumption) }
                    NavigationLink("Favori") { WinePageHost(content: Self.makeTastedWine(contacts: [], favoriteOnly: true)) }
                    NavigationLink("Feuille de recommandation") { NoteSheetHost(sheet: .recommendation) }
                }
                Section("Retours") {
                    Button("Nous écrire") { feedbackShown = true }
                }
            }
            .navigationTitle("Debug")
        }
        .sheet(item: $paywallTrigger) { trigger in
            PremiumSheet(trigger: trigger)
                .environment(SubscriptionStore())
        }
        .sheet(isPresented: $feedbackShown) {
            FeedbackSheet()
        }
    }
}

extension DebugGallery {
    /// The review page on its sheet, as the scanner presents it, over the bundled label.
    private func scanReview(
        _ result: ScanResult, location: TastingLocationDraft? = nil, draft: ScanReviewDraft? = nil
    ) -> some View {
        let photo = result.beverageType == .wine
            ? Bundle.main.url(forResource: "etiquette", withExtension: "jpg").flatMap { try? Data(contentsOf: $0) }
            : nil
        return Color.black.ignoresSafeArea()
            .sheet(isPresented: .constant(true)) {
                NavigationStack {
                    ScanReviewPage(
                        scanResult: result, imageData: photo, initialLocation: location, draft: draft,
                        onSubmit: { _ in }
                    )
                }
            }
    }

    /// The producer above the name, and left out where the name already says it
    /// (Château Margaux, Domaine Tempier).
    private var wineList: some View {
        WineListContent(
            mode: .all,
            groups: [
                .init(label: "Octobre 2026", items: [
                    .init(id: "1", color: .white, domain: "Domaine Leflaive", name: "Les Pucelles", subtitle: "2019 • Bourgogne • 120 €", rating: 4, isFavorite: true, isInCellar: true),
                    .init(id: "2", color: .red, name: "Château Margaux", subtitle: "2018 • Bordeaux • 450 €", rating: 5, isFavorite: false, isInCellar: true),
                    .init(id: "3", color: .white, domain: "Didier Dagueneau", name: "Pouilly-Fumé Silex", subtitle: "2021 • Loire", rating: nil, isFavorite: false),
                ]),
                .init(label: "Septembre 2026", items: [
                    .init(id: "4", color: .rosé, name: "Domaine Tempier", subtitle: "2022 • Bandol", rating: 3, isFavorite: false, isInCellar: true, ownerName: "Marie"),
                    .init(id: "5", color: .red, domain: "Domaine Jean-Louis Chave", name: "Hermitage", subtitle: "2017 • Rhône • Offert par Paul D.", rating: 5, isFavorite: true),
                    .init(id: "6", beverageType: .beer, color: nil, domain: "Brasserie d'Achouffe", name: "La Chouffe", subtitle: "Belgique", rating: nil, isFavorite: false),
                ]),
            ],
            onWineTapped: { _ in }
        )
        .navigationTitle("Mes Vins")
    }

    /// The home tab's recent moves, the producer written on each bottle's label.
    private var producerDashboard: some View {
        DashboardPage(content: .sample, onRecentTapped: { journalShown = true })
            .sheet(isPresented: $journalShown) { JournalScreen(preview: .sample) }
    }

    /// A relaunch on last session's wines, before the server has answered.
    private var cachedList: some View {
        WineListContent(
            mode: .all,
            groups: [
                .init(label: "Septembre 2026", items: [
                    .init(id: "1", color: .red, name: "Château La Sauvageonne", subtitle: "2018 • Languedoc", rating: 4, isFavorite: true, isInCellar: true),
                    .init(id: "2", color: .white, name: "Pouilly-Fumé", subtitle: "2021 • Loire", rating: 5, isFavorite: false),
                ]),
                .init(label: "Août 2026", items: [
                    .init(id: "3", color: .rosé, name: "Domaine Tempier", subtitle: "2022 • Bandol", rating: 3, isFavorite: false, isInCellar: true, ownerName: "Marie"),
                ]),
            ],
            onWineTapped: { _ in }
        )
        .navigationTitle("Mes Vins")
    }

    /// The bottom of a list with another page on its way: the sentinel row spins
    /// below the last wine, on the list's background rather than on a card.
    private var paginatedList: some View {
        WineListContent(
            mode: .all,
            groups: [
                .init(label: "Septembre 2026", items: [
                    .init(id: "1", color: .red, name: "Château La Sauvageonne", subtitle: "2018 • Languedoc", rating: 4, isFavorite: true, isInCellar: true),
                    .init(id: "2", color: .white, name: "Pouilly-Fumé", subtitle: "2021 • Loire", rating: 5, isFavorite: false),
                ]),
            ],
            hasMore: true,
            onWineTapped: { _ in }
        )
        .navigationTitle("Mes Vins")
    }

    /// The home tab reopened on last session's figures.
    private var cachedDashboard: some View {
        DashboardPage(content: .sample)
    }

    /// The cellar tab reopened on last session's wines.
    private var cachedCellar: some View {
        DebugCellarHost()
    }
}

/// The home tab as an admin sees it: the metrics button beside Settings, opening the
/// Admin screen in a sheet on sample figures.
private struct AdminDashboard: View {
    @State var adminShown = false
    var metrics: AdminMetrics = .preview

    var body: some View {
        DashboardPage(content: .sample, onAdminTapped: { adminShown = true })
        .sheet(isPresented: $adminShown) {
            NavigationStack {
                AdminPage(metrics: metrics)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        ToolbarIconButton(title: "Fermer", systemImage: "xmark", role: .cancel) {
                            adminShown = false
                        }
                    }
                }
            }
        }
    }
}

/// The wine detail's note sheets, open over a plain screen as the detail opens
/// them: tap the comment field to see how they make room for the keyboard.
private struct NoteSheetHost: View {
    enum Sheet { case consumption, recommendation }

    let sheet: Sheet
    @State private var shown = true

    var body: some View {
        Button("Rouvrir") { shown = true }
            .sheet(isPresented: $shown) {
                switch sheet {
                case .consumption: ConsumptionSheet { _, _, _, _ in }
                case .recommendation: RecommendationSheet { _, _ in }
                }
            }
    }
}

/// A wine's sheet in the cellar, opened as the app opens it, over a plain screen,
/// with its toolbar: the hero, the slot and the drinking window from fixtures.
extension DebugGallery {
    /// A bottle taken out and drunk, with a drinking window on record: mapped as the
    /// live sheet maps it: no slot, and the window's years closing the history.
    static var tastedWine: WineDetailPage.Content { makeTastedWine(contacts: ["Jean", "Marie"]) }

    private static func makeTastedWine(contacts: [String], favoriteOnly: Bool = false, recipient: String? = nil) -> WineDetailPage.Content {
        let day: (Int, Int, Int) -> Date = { y, m, d in
            Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d)) ?? .now
        }
        let wine = UserWineDetail(
            id: "debug-tasted", name: "Pavillon Rouge", color: .red, domain: "Château Margaux",
            vintage: 2015, appellation: "Margaux", cuvee: "Pavillon Rouge", region: "Bordeaux",
            country: "France", grapeVarieties: ["Cabernet Sauvignon", "Merlot"],
            alcoholContent: 13.5, classification: nil, purchasePrice: 250, purchaseDate: "2026-09-12",
            drinkFrom: 2025, drinkUntil: 2040, notes: nil, giftedBy: nil,
            createdAt: day(2026, 9, 12), updatedAt: day(2026, 11, 8),
            cellar: nil,
            consumption: recipient != nil ? nil : favoriteOnly ? ConsumptionInfo(
                consumedDate: nil, rating: nil, tastingNotes: nil, contacts: nil, favorite: true
            ) : ConsumptionInfo(
                consumedDate: day(2026, 11, 8), rating: 4,
                tastingNotes: "Très belle tension, tanins fondus, une longue finale sur le cassis.",
                contacts: contacts, favorite: false
            ),
            gift: recipient.map { GiftInfo(giftedDate: day(2026, 11, 8), recipientName: $0) }, recommendation: RecommendationInfo(recommenderName: "Marie", comment: "Garde-le pour un gigot d'agneau, il est superbe."),
            latitude: 45.0436, longitude: -0.6731, placeName: "Margaux, France",
            moves: [
                CellarMove(kind: .removed, date: day(2026, 11, 8), place: "A1"),
                CellarMove(kind: .placed, date: day(2026, 10, 4), place: "A1"),
            ]
        )
        return WineDetailView.mapContent(wine, cellars: [], isUploadingAttachment: false)
    }

    fileprivate static let invoice: URL = {
        let url = URL.temporaryDirectory.appending(path: "gallery-invoice.pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 240, height: 320))
        try? renderer.writePDF(to: url) { context in
            context.beginPage()
            let ink = UIColor(red: 0.55, green: 0.14, blue: 0.26, alpha: 1)
            ("FACTURE" as NSString).draw(at: CGPoint(x: 20, y: 55), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 24), .foregroundColor: ink,
            ])
            ink.setFill()
            UIRectFill(CGRect(x: 20, y: 100, width: 200, height: 10))
            UIColor.lightGray.setFill()
            for y in stride(from: 126, through: 206, by: 20) {
                UIRectFill(CGRect(x: 20, y: y, width: 115, height: 5))
                UIRectFill(CGRect(x: 180, y: y, width: 40, height: 5))
            }
        }
        return url
    }()

    /// A bottle in the cellar carrying every fact a wine can have, to see how each one
    /// shows: the cellar named among two, a classification, a gift received, a
    /// recommendation, notes, a rating, the place and two files. Mapped as the live
    /// page maps it.
    static var completeWine: WineDetailPage.Content { makeWine(missingDetails: false) }

    /// Where the debug wine's bottles stand: this one alone, the same wine in three
    /// cellars, several bottles in a large reserve, or more than the tile shows at once.
    enum DebugStock { case single, cellars, reserve, crowded, crowdedReserve }

    private static func makeWine(missingDetails: Bool, rating: Int? = 4, stock: DebugStock = .single) -> WineDetailPage.Content {
        let day: (Int, Int, Int) -> Date = { y, m, d in
            Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d)) ?? .now
        }
        let cellars = [
            CellarSummary(id: "main", name: nil, isPrimary: true, rows: 6, cols: 8),
            CellarSummary(id: "lower", name: "Cave du bas", isPrimary: false, rows: 4, cols: 6),
            CellarSummary(id: "garage", name: "Garage", isPrimary: false, rows: 3, cols: 6),
            CellarSummary(id: "reserve", name: "Grande réserve", isPrimary: false, rows: 26, cols: 100),
        ]
        let slot: (String, Int, Int) -> CuveeSlot = { cellar, row, col in
            CuveeSlot(beverageId: "debug-\(cellar)-\(row)-\(col)", cellarId: cellar, row: row, col: col,
                      rowLabel: String(UnicodeScalar(UInt8(65 + row))), colLabel: col + 1)
        }
        let reserve = [slot("reserve", 2, 7), slot("reserve", 2, 8), slot("reserve", 2, 9),
                       slot("reserve", 12, 62), slot("reserve", 12, 63), slot("reserve", 23, 91)]
        let cuveeSlots: [CuveeSlot] = switch stock {
        case .single: []
        case .cellars: [slot("lower", 0, 0), slot("lower", 0, 4), slot("garage", 0, 5)] + reserve
        case .reserve: reserve
        case .crowded: (0..<3).flatMap { row in (0..<4).map { slot("lower", row, $0) } } + [slot("garage", 0, 5)]
        case .crowdedReserve: reserve + [slot("reserve", 7, 41), slot("reserve", 18, 80), slot("reserve", 23, 54), slot("reserve", 23, 57)]
        }
        let own = stock == .reserve || stock == .crowdedReserve ? CellarInfo(row: "C", col: 8, dateIn: day(2026, 10, 4), dateOut: nil,
                                                 cellarId: "reserve", rowIndex: 2, colIndex: 7)
            : CellarInfo(row: "A", col: 1, dateIn: day(2026, 10, 4), dateOut: nil,
                         cellarId: "lower", rowIndex: 0, colIndex: 0)
        var attachments: [BeverageAttachment] = []
        if let label = Bundle.main.url(forResource: "etiquette", withExtension: "jpg") {
            attachments.append(BeverageAttachment(
                id: "label", kind: .image, fileName: "Étiquette", contentType: "image/jpeg",
                size: 51_511, url: label, createdAt: day(2026, 10, 4)
            ))
        }
        attachments.append(BeverageAttachment(
            id: "invoice", kind: .document, fileName: "facture.pdf", contentType: "application/pdf",
            size: 88_000, url: invoice, createdAt: day(2026, 10, 4)
        ))
        let wine = UserWineDetail(
            id: "debug-complete", name: "Pavillon Rouge du Château Margaux", color: .red,
            domain: "Château Margaux", vintage: 2015, appellation: "Margaux", cuvee: "Pavillon Rouge",
            region: "Bordeaux", country: "France", grapeVarieties: ["Cabernet Sauvignon", "Merlot"],
            alcoholContent: 13.5, classification: "Premier Grand Cru Classé", purchasePrice: 250,
            purchaseDate: "2026-09-12", drinkFrom: 2025, drinkUntil: 2040,
            notes: "Acheté chez Lavinia pour les 40 ans de Paul. À carafer deux heures avant.",
            giftedBy: missingDetails ? nil : "Julien", createdAt: day(2026, 9, 12), updatedAt: day(2026, 11, 8),
            cellar: own,
            consumption: ConsumptionInfo(consumedDate: nil, rating: rating, tastingNotes: nil, contacts: nil, favorite: true),
            gift: nil,
            recommendation: missingDetails ? nil : RecommendationInfo(recommenderName: "Marie", comment: "Le second vin de Margaux, à attendre encore cinq ans."),
            latitude: 45.0436, longitude: -0.6731, placeName: "Margaux, France",
            attachments: attachments,
            // Placed in the garage, then moved to the lower cellar by a housemate: a removal and a placement
            // on the same day, most recent first as the journal gives them.
            moves: [
                CellarMove(kind: .placed, date: day(2026, 11, 2), place: "A1", byName: "Marie", cellar: .init(id: "lower", name: "Cave du bas")),
                CellarMove(kind: .removed, date: day(2026, 11, 2), place: "B3", byName: "Marie", cellar: .init(id: "garage", name: "Garage")),
                CellarMove(kind: .placed, date: day(2026, 10, 4), place: "B3", cellar: .init(id: "garage", name: "Garage")),
            ],
            opinions: WineOpinion.previewThread,
            cuveeSlots: cuveeSlots
        )
        return WineDetailView.mapContent(wine, cellars: cellars, isUploadingAttachment: false)
    }

    /// A bottle whose price is followed, given by someone or not, its tasting place known
    /// or still to add.
    fileprivate static func pricedWine(
        _ trend: PriceTrend = .sample(from: 24, to: 34), giver: Bool = false, placed: Bool = true
    ) -> WineDetailPage.Content {
        var content = placed ? makeWine(missingDetails: true) : bareWine
        content.priceTrend = trend
        if giver { content.giver = .init(name: "Julie") }
        return content
    }

    /// A bottle in the cellar with nothing around it: no price, no place, nobody.
    fileprivate static var bareWine: WineDetailPage.Content {
        var content = makeWine(missingDetails: true)
        content.latitude = nil
        content.longitude = nil
        content.placeName = nil
        return content
    }

    static var sharedWine: WineDetailPage.Content { shared(completeWine) }

    /// The bottle of someone else in the household: read, not edited.
    fileprivate static func shared(_ wine: WineDetailPage.Content) -> WineDetailPage.Content {
        var content = wine
        content.canEdit = false
        content.canAttach = false
        return content
    }

    static var fullWine: WineDetailPage.Content {
        var content = completeWine
        content.attachments = (1...5).map { index in
            BeverageAttachment(
                id: "file-\(index)", kind: .document, fileName: "fiche-\(index).pdf", contentType: "application/pdf",
                size: 88_000, url: invoice, createdAt: .now
            )
        }
        return content
    }

    /// A wine from abroad, its country written in its own language: the Moselle's
    /// photograph on the sheet, as on the home.
    static var foreignWine: WineDetailPage.Content {
        var content = WineDetailView.previewContent(WineSheetPreview(
            id: "debug-foreign", name: "Wehlener Sonnenuhr", color: .white,
            producer: "Weingut Dr. Loosen", vintage: 2021, appellation: "Mosel", region: "Mosel",
            country: "Deutschland", labelFamily: .germany, isInCellar: true, rating: 4
        ))
        content.phase = .loaded
        return content
    }

    /// The same bottle as the row of the list knows it: the sheet opens on this hero
    /// while the wine is on its way.
    static var completeWineOpening: WineDetailPage.Content {
        WineDetailView.previewContent(WineSheetPreview(
            id: "debug-complete", name: "Pavillon Rouge du Château Margaux", color: .red,
            producer: "Château Margaux", vintage: 2015, appellation: "Margaux", region: "Bordeaux",
            country: "France", classification: "Premier Grand Cru Classé", isInCellar: true, rating: 4, isFavorite: true
        ))
    }
}

/// A tap on any card simulates a fast refresh over cached data and then a lost
/// connection. Neither response reads or writes the signed-in household's cache.
private struct DebugCellarRefresh: View {
    private static func wines(updated: Bool) -> [CellarCuvee] {
        let grid = CellarCuvee.previews.prefix(updated ? 4 : 3).enumerated().map { index, cuvee in
            let row = index < 2 ? 0 : 1
            let col = [4, 1, 1, 3][index]
            let slots = (col...(updated && index == 0 ? 5 : col)).map { column in
                CuveeSlot(
                    beverageId: "\(cuvee.key)-\(column - col + 1)", cellarId: "bas",
                    row: row, col: column, rowLabel: row == 0 ? "A" : "B", colLabel: column + 1,
                    price: cuvee.wine.purchasePrice
                )
            }
            return CellarCuvee(key: cuvee.key, wine: cuvee.wine, slots: slots)
        }
        return grid + CellarCuvee.cupboard
    }

    @State private var model = CellarGridViewModel(preview: CellarSnapshot(
        cuvees: wines(updated: false), cellars: CellarSummary.withCupboard, isComplete: true
    ))

    var body: some View {
        NavigationStack {
            CellarPage(
                cellars: model.cellars, search: .constant(CaveSearch()),
                cards: model.cards, rails: model.rails
            ) { action in
                guard case .openWine = action else { return }
                let offline = model.cuvees.contains { $0.key == "blanc" }
                await model.load { _, _ in
                    if offline { throw URLError(.notConnectedToInternet) }
                    return CellarOverview(
                        cellars: CellarSummary.withCupboard,
                        cuvees: CuveesPage(cuvees: Self.wines(updated: true), hasMore: false)
                    )
                }
            }
            .overlay {
                if model.error != nil {
                    Color.clear.frame(width: 1, height: 1)
                        .accessibilityElement()
                        .accessibilityIdentifier("cave-refresh-offline")
                }
            }
        }
    }
}

/// Page one has only Ardbeg in the cupboard. The first two wines on its rail
/// arrive on page two, since the API orders by name and the rail by position.
private struct DebugCellarReturn: View {
    @MainActor @Observable
    final class Feed {
        let wines: [CellarCuvee]
        var pending: CheckedContinuation<Void, Never>?
        private var opened = false

        init() {
            let names = [
                "Aloxe-Corton", "Bandol", "Beaune", "Brouilly", "Cahors", "Cairanne",
                "Chablis", "Chambolle", "Champagne", "Chassagne", "Chinon", "Chiroubles",
                "Chorey", "Château Canon", "Château Figeac", "Château Haut-Brion", "Château Latour",
                "Château Margaux", "Château Palmer",
            ]
            let grid = names.enumerated().map { index, name in
                let id = "kitchen-\(index)"
                let row = index / 5
                let slot = CuveeSlot(
                    beverageId: id, cellarId: "kitchen", row: row, col: index % 5,
                    rowLabel: ["A", "B", "C", "D"][row], colLabel: index % 5 + 1
                )
                let wine = Wine(
                    id: id, name: name, color: index % 3 == 0 ? .white : .red,
                    vintage: 2018 + index % 6, isInCellar: true, createdAt: .now, updatedAt: .now
                )
                return CellarCuvee(key: id, wine: wine, slots: [slot])
            }
            wines = (grid + CellarCuvee.cupboard).sorted { $0.wine.name < $1.wine.name }
        }

        func page(limit: Int, after: String?, cellar: String?) async -> CuveesPage {
            if cellar == nil, after == nil {
                if opened { await withCheckedContinuation { pending = $0 } }
                opened = true
            }
            let matching = wines.filter { wine in cellar == nil || wine.slots.first?.cellarId == cellar }
            let start = matching.firstIndex { $0.key == after }.map { $0 + 1 } ?? 0
            // Stands for a cave larger than the server's largest page.
            let size = min(limit, 20)
            return CuveesPage(cuvees: Array(matching.dropFirst(start).prefix(size)), hasMore: start + size < matching.count)
        }
    }

    @State private var feed: Feed
    @State private var model: CellarGridViewModel

    init() {
        let feed = Feed()
        let snapshot = CellarSnapshot(cuvees: Array(feed.wines.prefix(20)), cellars: [
            CellarSummary(id: "kitchen", name: "Cuisine", isPrimary: true, rows: 4, cols: 5, placedCount: 19),
            .cupboard,
        ])
        _feed = State(initialValue: feed)
        _model = State(initialValue: CellarGridViewModel(preview: snapshot, fetchPage: feed.page))
    }

    var body: some View {
        NavigationStack {
            CellarPage(
                cellars: model.cellars, selectedCellarId: $model.selectedCellarId, search: .constant(CaveSearch()),
                knowsFreeSlots: model.knowsFreeSlots, isLoading: !model.hasContent && model.isLoading,
                movesForward: model.movesForward, cards: model.cards, rails: model.rails,
                cuveesHasMore: model.cuveesHasMore && !model.isLoading
            ) { action in
                switch action {
                case .loadMoreCuvees: await model.loadMoreCuvees()
                case .openWine:
                    feed.pending?.resume()
                    feed.pending = nil
                default: break
                }
            }
            .task { await model.load(includeOverview: false) }
            .overlay {
                let state = feed.pending != nil ? "waiting" : model.isLoading ? "loading" : "ready"
                Color.clear.frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityIdentifier("cave-return-\(model.selectedCellarId ?? "all")-\(model.cards.count)-\(state)")
            }
        }
    }
}

/// The cave on its preview cellars: every cellar, or the one given with
/// `-debugCellar <id>`, searched for the text of `-debugSearch <text>`.
private struct DebugCellarHost: View {
    @State private var journalShown = false
    @State private var search: CaveSearch = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-debugSearch"), index + 1 < arguments.count else { return CaveSearch() }
        return CaveSearch(text: arguments[index + 1])
    }()
    @State private var freeOnly = ProcessInfo.processInfo.arguments.contains("-debugFreeOnly")
    @State private var freeSlot: SlotTarget?
    @State private var filling: SlotTarget?
    @State private var selected: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-debugCellar"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }()

    var body: some View {
        let cards = CellarCuvee.previews.compactMap { cuvee -> CaveCuveeCard.Item? in
            let slots = cuvee.slots.filter { selected == nil || $0.cellarId == selected }
            guard !slots.isEmpty else { return nil }
            return CaveCuveeCard.Item(
                cuvee: CellarCuvee(key: cuvee.key, wine: cuvee.wine, slots: slots)
            )
        }
        NavigationStack {
            CellarPage(
                cellars: CellarSummary.previews, selectedCellarId: $selected,
                search: $search, freeOnly: $freeOnly, knowsFreeSlots: true, cards: cards
            ) { action in
                if case .showJournal = action { journalShown = true }
                if case let .openFreeSlot(target) = action { freeSlot = target }
            }
            .sheet(isPresented: $journalShown) {
                JournalScreen(cellar: CellarSummary.previews.first { $0.id == selected }, preview: .sample(cellarID: selected))
            }
            .sheet(item: $freeSlot) { target in
                FreeSlotPage(label: target.label, cellarName: target.cellarName) { action in
                    freeSlot = nil
                    if case .move = action { filling = target }
                }
            }
            .sheet(item: $filling) { target in
                BottleMovePage(
                    purpose: .fill(label: target.label), choices: SlotChoice.previews,
                    cellarName: target.cellarName, mover: ErrorPresenter(),
                    onClose: { filling = nil }, onConfirm: { _ in filling = nil }
                )
            }
        }
    }
}

private struct WinePageHost: View {
    var content: WineDetailPage.Content = .preview
    /// When set, the page opens on it and settles on `content` two seconds later,
    /// as the live sheet does when the wine answers.
    var opening: WineDetailPage.Content?
    @State private var opened: WineIdWrapper?
    @State private var hasAnswered = false
    @State private var edited: WineDetailPage.Content?
    @State private var peopleTarget: WinePeopleSheet.Target?
    @State private var showRecommendation = false
    @State private var showConsumption = false
    @State private var showLocationMap = false
    @State private var showPrice = ProcessInfo.processInfo.arguments.contains("-debugPriceSheet")

    private func perform(_ action: WineDetailPage.Action) {
        var updated = edited ?? content
        switch action {
        case .rate(let stars):
            updated.hero.rating = stars
        case .editRecommendation:
            showRecommendation = true
            return
        case .addPeople(let target):
            peopleTarget = target
            return
        case .removeFromCellar:
            showConsumption = true
            return
        case .showLocation:
            showLocationMap = true
            return
        case .showPrice:
            showPrice = true
            return
        case .addAttachment:
            updated.attachments.append(BeverageAttachment(
                id: UUID().uuidString, kind: .document,
                fileName: "fiche.pdf", contentType: "application/pdf", size: 1024,
                url: DebugGallery.invoice, createdAt: .now
            ))
            updated.addedAttachmentID = updated.attachments.last?.id
        case .deleteAttachment(let file):
            updated.attachments.removeAll { $0.id == file.id }
        default: return
        }
        edited = updated
    }

    var body: some View {
        NavigationStack {
            Button("Rouvrir") {
                hasAnswered = false
                opened = WineIdWrapper(id: "1")
            }
                // Pushed once the stack is up, as a tapped row pushes it in the app.
                .task { opened = WineIdWrapper(id: "1") }
                .pushesDetail(item: $opened) { _ in
                    WineDetailPage(content: edited ?? (hasAnswered ? content : opening ?? content), onAction: perform, onSaveComment: { text in
                        var updated = edited ?? content
                        updated.opinions.removeAll(where: \.isMine)
                        if let text {
                            updated.opinions.append(WineOpinion(
                                isMine: true, authorName: nil, comment: text, rating: nil, favorite: false, saidAt: .now
                            ))
                        }
                        edited = updated
                        return true
                    })
                        .task {
                            guard opening != nil else { return }
                            try? await Task.sleep(for: .seconds(2))
                            withAnimation(.smooth(duration: 0.4)) { hasAnswered = true }
                        }
                        .navigationBarTitleDisplayMode(.inline)
                        .sheet(isPresented: $showLocationMap) {
                            let wine = edited ?? content
                            if let latitude = wine.latitude, let longitude = wine.longitude {
                                LocationMapSheet(latitude: latitude, longitude: longitude, placeName: wine.placeName, onAdjust: {})
                            }
                        }
                        .sheet(item: $peopleTarget) { target in
                            WinePeopleSheet(target: target, contacts: (edited ?? content).people(for: target)) { names in
                                var updated = edited ?? content
                                if target == .company {
                                    if updated.consumption == nil { updated.consumption = .init() }
                                    updated.consumption?.contacts = names
                                } else {
                                    updated.giver = names.first
                                }
                                edited = updated
                                peopleTarget = nil
                            }
                        }
                        .sheet(isPresented: $showPrice) {
                            if let trend = (edited ?? content).priceTrend {
                                PriceTrendSheet(trend: trend) { price in
                                    try? await Task.sleep(for: .seconds(1))
                                    let entry = PriceTrend.Point(price: price, date: trend.entry.date)
                                    var updated = edited ?? content
                                    updated.priceTrend = PriceTrend(points: [entry] + trend.points.dropFirst())
                                    edited = updated
                                }
                            }
                        }
                        .sheet(isPresented: $showRecommendation) {
                            let info = (edited ?? content).recommendation
                            RecommendationSheet(
                                initial: info.map { .init(recommenderName: $0.recommenderName, comment: $0.comment) },
                                contact: info?.person
                            ) { person, comment in
                                var updated = edited ?? content
                                updated.recommendation = .init(
                                    recommenderName: person?.name, thumbnail: person?.thumbnail, comment: comment
                                )
                                edited = updated
                                showRecommendation = false
                            }
                        }
                        .sheet(isPresented: $showConsumption) {
                            ConsumptionSheet(contacts: (edited ?? content).consumption?.contacts ?? []) { _, _, _, _ in
                                showConsumption = false
                            }
                        }
                        .toolbar {
                            ToolbarItemGroup {
                                WineFavoriteButton(isFavorite: (edited ?? content).hero.isFavorite) {
                                    var updated = edited ?? content
                                    updated.hero.isFavorite.toggle()
                                    edited = updated
                                }
                                Menu {
                                    Button("Modifier", systemImage: "pencil") {}
                                } label: {
                                    Image(systemName: "ellipsis")
                                }
                            }
                        }
                }
        }
    }
}

/// `sheet(item:)` needs an identity; the case name is one.
extension PremiumTrigger: Identifiable {
    var id: String { String(describing: self) }
}

#Preview {
    DebugGallery()
}
#endif
