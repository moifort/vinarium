import SwiftUI

/// One drink’s page: the bottle standing in its landscape up under the toolbar,
/// then a sheet rising over the landscape's foot with the wine's name in a serif,
/// the domain and the vintage, its colour and region. The cellar and tasting place
/// precede the history and facts. Comments close the sheet. While the
/// bottle is in the cellar, "Sortir de la cave" and the move stay at the foot of the
/// screen. Only what is known is drawn. Pure and previewable: the screen owns the
/// sheets and the calls, the page says what was tapped.
struct WineDetailPage: View {
    let content: Content
    var onAction: (Action) -> Void = { _ in }
    var onRefresh: () async -> Void = {}
    var onSaveComment: (Comment, String?) async -> Bool = { _, _ in false }

    enum Comment: Hashable {
        case bottle, tasting
    }

    private struct CommentRequest: Equatable {
        let target: Comment
        let id = UUID()
    }

    @State private var editing: Comment?
    @State private var commentRequest: CommentRequest?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The landscape's height, status bar included.
    nonisolated static let heroHeight: CGFloat = 419

    enum Action {
        case removeFromCellar
        case rate(Int)
        case move
        case edit
        case editLocation
        case editRecommendation
        case addAttachment
        case openAttachment(BeverageAttachment)
        case deleteAttachment(BeverageAttachment)
    }

    private var showsDock: Bool { content.hero.isInCellar && content.phase == .loaded }

    var body: some View {
        ScrollViewReader { proxy in
            page
                .onChange(of: commentRequest) {
                    if let commentRequest {
                        reveal(commentRequest.target, in: proxy)
                    }
                }
                .task(id: editing) {
                    guard let editing else { return }
                    // Let the keyboard and composer settle before aligning the bubble.
                    do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
                    reveal(editing, in: proxy)
                }
        }
    }

    private func reveal(_ target: Comment, in proxy: ScrollViewProxy) {
        withAnimation(.smooth) {
            if content.text(for: target) != nil {
                proxy.scrollTo(target, anchor: editing == nil ? .center : .bottom)
            } else {
                proxy.scrollTo("comment-end", anchor: .bottom)
            }
        }
    }

    private var page: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(spacing: 0) {
                    title
                    switch content.phase {
                    case .loading:
                        ProgressView()
                            .controlSize(.large)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 56)
                            .transition(.opacity)
                    case .failed:
                        // The title stays; a pull tries again.
                        EmptyView()
                    case .loaded:
                        details
                            .transition(.opacity.combined(with: .offset(y: 16)))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 27)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
                .background(
                    Color(.systemBackground),
                    in: UnevenRoundedRectangle(topLeadingRadius: 33, topTrailingRadius: 33, style: .continuous)
                )
                .padding(.top, -38)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color(.systemBackground))
        .refreshable { await onRefresh() }
        .safeAreaInset(edge: .bottom) {
            if let editing {
                WineCommentComposer(
                    current: content.text(for: editing),
                    onCancel: { self.editing = nil }
                ) { text in
                    guard await onSaveComment(editing, text) else { return false }
                    self.editing = nil
                    commentRequest = CommentRequest(target: editing)
                    return true
                }
                .id(editing)
            } else if showsDock {
                dock
            }
        }
    }

    // MARK: - Hero

    /// The vineyard, stretched when the page is pulled down, and the bottle standing
    /// in it.
    private var hero: some View {
        ZStack(alignment: .top) {
            landscape
                .visualEffect { view, proxy in
                    let pull = max(proxy.frame(in: .scrollView).minY, 0)
                    return view.scaleEffect(1 + pull / Self.heroHeight, anchor: .bottom)
                }
            BottleArtwork(
                style: content.hero.bottle.style,
                producer: content.hero.bottle.text.producer,
                name: content.hero.bottle.text.name,
                vintage: content.hero.bottle.text.vintage,
                appellation: content.hero.bottle.text.appellation,
                classification: content.hero.bottle.text.classification,
                height: 292
            )
            .background(alignment: .bottom) {
                Ellipse()
                    .fill(Color(hex: 0x180716).opacity(0.8))
                    .frame(width: 150, height: 13)
                    .blur(radius: 5)
                    .offset(y: 4)
            }
            .padding(.top, 68)
        }
        .frame(height: Self.heroHeight)
        .frame(maxWidth: .infinity)
    }

    /// The same landscape as on the home, with a painting if the catalogue is unavailable.
    @ViewBuilder
    private var landscape: some View {
        if content.hero.photo != nil || content.hero.awaitsOrigin {
            VineyardPhoto(entry: content.hero.photo, layout: .sheet)
        } else {
            VineyardLandscape(scene: content.hero.scene, layout: .page)
        }
    }

    private var title: some View {
        VStack(spacing: 0) {
            Text(content.hero.name)
                .font(.system(size: 34, weight: .medium, design: .serif))
                .tracking(-1.4)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                detailsUnderName
            }
            .padding(.horizontal, showsCommentsButton && !content.hero.isInCellar ? 44 : 0)
            .frame(maxWidth: .infinity, minHeight: showsCommentsButton ? 44 : 0)
            .overlay(alignment: .bottomTrailing) {
                if showsCommentsButton {
                    Button(action: showComment) {
                        Image(systemName: "text.bubble")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(Color.wineInk)
                            .frame(width: 38, height: 38)
                            .background(Color(.secondarySystemBackground), in: .circle)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Commentaires")
                    .accessibilityIdentifier("wine-detail-comments")
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var showsCommentsButton: Bool { content.phase == .loaded }

    @ViewBuilder private var detailsUnderName: some View {
        if let subtitle = content.hero.subtitle {
            Text(subtitle)
                .font(.system(size: 17, weight: .semibold))
                .tracking(-0.45)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
        }
        if let origin = content.hero.origin {
            HStack(spacing: 7) {
                Circle()
                    .fill(content.hero.bottle.style.template.map { Color(artworkHex: $0.swatch) } ?? content.hero.tint.swatch)
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(origin)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .font(.system(size: 15))
            .foregroundStyle(.secondary)
            .padding(.top, 6)
        }
        if content.hero.isInCellar {
            rating
                .padding(.top, 12)
                // Rating waits for the wine itself.
                .allowsHitTesting(content.phase == .loaded)
        }
    }

    /// Five stars under the title: a tap sets the rating in place, without a sheet.
    private var rating: some View {
        let stars = content.hero.rating ?? 0
        return HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { star in
                Button { onAction(.rate(star)) } label: {
                    Image(systemName: star <= stars ? "star.fill" : "star")
                        .font(.system(size: 15))
                        .foregroundStyle(star <= stars ? AnyShapeStyle(Color.wine) : AnyShapeStyle(.tertiary))
                        .frame(width: 26, height: 30)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Note : \(stars) sur \(5)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if stars < 5 { onAction(.rate(stars + 1)) }
            case .decrement: if stars > 1 { onAction(.rate(stars - 1)) }
            @unknown default: break
            }
        }
        .accessibilityIdentifier("hero-rating")
    }

    // MARK: - Details

    private var locations: some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            if let slot = content.slot {
                CellarStockRow(
                    position: slot.position,
                    status: slot.status,
                    cellarName: slot.cellarName,
                    grid: slot.grid,
                    onTap: { onAction(.move) }
                )
            }
            if content.canEdit || content.hasLocation {
                WineLocationMap(
                    placeName: content.placeName,
                    latitude: content.latitude,
                    longitude: content.longitude,
                    fullWidth: stacked || content.slot == nil,
                    canEdit: content.canEdit,
                    onTap: { onAction(.editLocation) }
                )
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, -4)
        .padding(.top, 19)
    }

    /// Everything under the title, once the wine has answered.
    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            if content.slot != nil || content.canEdit || content.hasLocation { locations }
            if !content.timeline.isEmpty {
                WineTimeline(steps: content.timeline)
            }
            block("Informations", detail: content.canEdit ? "modifier" : nil, action: { onAction(.edit) }) {
                WineFactList(facts: content.facts)
            }
            if let consumption = content.consumption, consumption.hasFacts {
                block("Consommé") { consumptionBody(consumption) }
            }
            if content.canAttach || !content.attachments.isEmpty {
                block("Pièces jointes") {
                    AttachmentShelf(
                        attachments: content.attachments,
                        canEdit: content.canAttach,
                        isUploading: content.isUploadingAttachment,
                        onAdd: { onAction(.addAttachment) },
                        onOpen: { onAction(.openAttachment($0)) },
                        onDelete: { onAction(.deleteAttachment($0)) }
                    )
                    .padding(.horizontal, -24)
                }
            }
            comments
            Color.clear.frame(height: 1).id("comment-end")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A shared bottle's notes belong to its owner. The tasting always belongs
    /// to the viewer, even in a shared cellar.
    private func showComment() {
        if let target = editing ?? content.myComment {
            commentRequest = CommentRequest(target: target)
        } else {
            editing = content.canEdit ? .bottle : .tasting
        }
    }

    @ViewBuilder private var comments: some View {
        let tastingNotes = content.consumption?.tastingNotes
        if content.recommendation != nil || content.notes != nil || tastingNotes != nil {
            block("Commentaires") {
                VStack(spacing: 10) {
                    if let recommendation = content.recommendation {
                        MessageBubble(
                            text: recommendation.comment ?? String(localized: "Je te le conseille."),
                            sender: recommendation.recommenderName ?? String(localized: "Conseillé"),
                            action: content.canEdit ? { onAction(.editRecommendation) } : nil
                        )
                        .accessibilityIdentifier("wine-recommendation-comment")
                    }
                    if let notes = content.notes {
                        MessageBubble(
                            text: notes,
                            isMine: content.canEdit,
                            sender: content.ownerName,
                            action: content.canEdit && editing == nil ? { editing = .bottle } : nil
                        )
                        .opacity(editing == .bottle ? 0.4 : 1)
                        .accessibilityIdentifier("wine-notes")
                        .id(Comment.bottle)
                    }
                    if let tastingNotes {
                        if let date = content.consumption?.date {
                            Text(verbatim: date.formatted(.dateTime.month(.wide).year()).capitalized(with: .current))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.top, 4)
                        }
                        MessageBubble(text: tastingNotes, isMine: true, action: editing == nil ? { editing = .tasting } : nil)
                            .opacity(editing == .tasting ? 0.4 : 1)
                            .accessibilityIdentifier("wine-tasting-notes")
                            .id(Comment.tasting)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    private func block(
        _ title: LocalizedStringKey,
        detail: LocalizedStringKey? = nil,
        action: @escaping () -> Void = {},
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 19, weight: .semibold))
                    .tracking(-0.5)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let detail {
                    Button(action: action) {
                        Text(detail)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color.wineInk)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("wine-detail-edit")
                }
            }
            content()
        }
        .padding(.top, 18)
        .padding(.bottom, 4)
    }

    private func consumptionBody(_ consumption: Content.Consumption) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if !consumption.facts.isEmpty {
                WineFactList(facts: consumption.facts)
            }
            if let rating = consumption.rating {
                HStack {
                    Text("Note")
                        .foregroundStyle(.secondary)
                    Spacer()
                    StarRatingView(rating: rating, font: .subheadline)
                        .foregroundStyle(Color.wine)
                }
                .font(.system(size: 16))
                .padding(.vertical, 12)
            }
        }
    }

    // MARK: - Dock

    /// Taking the bottle out, and moving it, at the foot of the screen over a fade.
    private var dock: some View {
        HStack(spacing: 12) {
            Button { onAction(.removeFromCellar) } label: {
                Label("Sortir de la cave", systemImage: "arrow.up")
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.35)
                    .frame(maxWidth: .infinity)
                    .frame(height: 57)
                    .foregroundStyle(Color.wineButtonInk)
                    .background(Color.wineButton, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("remove-from-cellar-button")

            Button { onAction(.move) } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 20, weight: .medium))
                    .frame(width: 57, height: 57)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(Text("Déplacer"))
            .accessibilityIdentifier("move-bottle-button")
        }
        .padding(.horizontal, 23)
        .padding(.top, 34)
        .padding(.bottom, 6)
        .background {
            LinearGradient(
                stops: [
                    .init(color: Color(.systemBackground).opacity(0), location: 0),
                    .init(color: Color(.systemBackground), location: 0.5),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }
}

// MARK: - Content

extension WineDetailPage {
    /// Everything the page draws, already worded: the screen maps the wine to it.
    struct Content {
        let hero: Hero
        /// Before the page's own request answers, only what the tapped row knew is
        /// drawn, over a spinner; once it answers, the rest settles in.
        var phase: Phase = .loaded
        var slot: Slot?
        let facts: [WineFactList.Fact]
        var consumption: Consumption?
        /// The bottle's life, oldest first, ending on the present.
        var timeline: [WineTimeline.Step] = []
        var recommendation: Recommendation?
        var placeName: String?
        var latitude: Double?
        var longitude: Double?
        var notes: String?
        var ownerName: String?
        var attachments: [BeverageAttachment] = []
        /// A housemate can edit their own tasting but not the bottle or its files.
        var canEdit = false
        var canAttach = false
        var isUploadingAttachment = false

        var myComment: Comment? {
            if canEdit, notes != nil { return .bottle }
            return consumption?.tastingNotes == nil ? nil : .tasting
        }

        func text(for comment: Comment) -> String? {
            comment == .bottle ? notes : consumption?.tastingNotes
        }

        var hasLocation: Bool { (latitude != nil && longitude != nil) || placeName?.isEmpty == false }

        enum Phase {
            case loading, failed, loaded
        }

        /// The landscape, the bottle and the words under it.
        struct Hero {
            let bottle: SpinningBottle.Wine
            let tint: WineTint
            /// The painted landscape of a drink that is not a wine.
            var scene: VineyardLandscape.Scene = .plain
            /// The landscape for the wine’s origin or the drink’s style.
            var photo: BeverageArtwork.Landscape? = nil
            /// A wine whose origin the tapped row did not know: its sky alone until the
            /// wine answers, never the neutral vineyard swapped for its own.
            var awaitsOrigin = false
            let name: String
            /// "Château Margaux · 2015".
            let subtitle: String?
            /// "Rouge · Margaux, Bordeaux": the colour and where it comes from.
            let origin: String?
            /// Whether the bottle stands in the cellar: the rating and the actions only
            /// make sense then.
            let isInCellar: Bool
            /// The stars given, from one to five; nil while the wine has none.
            let rating: Int?
        }

        struct Slot {
            let position: String
            /// "En cave depuis 3 mois".
            var status: String?
            var cellarName: String?
            var grid: CellarStockRow.Grid?
        }

        struct Consumption {
            let facts: [WineFactList.Fact]
            let rating: Int?
            var tastingNotes: String?
            var date: Date?

            /// The tasting's day, company or rating: its words alone go to the notes.
            var hasFacts: Bool { !facts.isEmpty || rating != nil }
        }

        struct Recommendation {
            let recommenderName: String?
            let comment: String?
        }
    }
}

extension WineDetailPage.Content.Hero {
    static let preview = WineDetailPage.Content.Hero(
        bottle: .init(
            style: .of(id: "1", beverageType: .wine, subtype: nil, color: .red, family: .chateau, vintage: 2015),
            text: .init(producer: "Château Margaux", name: "Pavillon Rouge", vintage: 2015, appellation: "Margaux", classification: nil, kind: nil)
        ),
        tint: .red,
        scene: .init(region: .bordeaux, vines: .red),
        photo: VineyardAtlas.photo(beverageType: .wine, country: "France", appellation: "Margaux", region: "Bordeaux"),
        name: "Pavillon Rouge",
        subtitle: "Château Margaux · 2015",
        origin: "Rouge · Margaux, Bordeaux",
        isInCellar: true,
        rating: 4
    )
}

extension WineDetailPage.Content {
    static let preview = WineDetailPage.Content(
        hero: .preview,
        slot: .init(position: "B4", status: "En cave depuis 3 mois", grid: .init(rows: 5, cols: 6, row: 1, col: 3)),
        facts: [
            .init(title: "Domaine", value: "Château Margaux", id: "producer"),
            .init(title: "Cuvée", value: "Pavillon Rouge", id: "cuvee"),
            .init(title: "Millésime", value: "2015", id: "vintage"),
            .init(title: "Alcool", value: "13,5 % vol", id: "alcohol"),
            .init(title: "Appellation", value: "Margaux", id: "appellation"),
            .init(title: "Région", value: "Bordeaux", id: "region"),
            .init(title: "Prix d'achat", value: "250 €", id: "price"),
            .init(title: "Cépages", value: "Cabernet Sauvignon, Merlot", isWide: true, id: "grapes"),
        ],
        timeline: WineTimeline.Step.previewInCellar,
        placeName: "Margaux, France",
        latitude: 45.0436,
        longitude: -0.6731,
        notes: "Cassis, cèdre et une pointe de violette. Les tanins se sont assouplis depuis la dernière dégustation.",
        canEdit: true,
        canAttach: true
    )
}

#Preview("In cellar") {
    NavigationStack {
        WineDetailPage(content: .preview)
            .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Opening") {
    var content = WineDetailPage.Content(hero: .preview, facts: [])
    content.phase = .loading
    return NavigationStack {
        WineDetailPage(content: content)
            .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Tasted") {
    var content = WineDetailPage.Content(
        hero: .init(
            bottle: .init(
                style: .of(id: "2", beverageType: .wine, subtype: nil, color: .white, family: .loire, vintage: 2022),
                text: .init(producer: nil, name: "Pouilly-Fumé", vintage: 2022, appellation: "Pouilly-Fumé", classification: nil, kind: nil)
            ),
            tint: .white,
            scene: .init(region: .loire, vines: .white),
            name: "Pouilly-Fumé",
            subtitle: "2022",
            origin: "Blanc · Pouilly-Fumé",
            isInCellar: false,
            rating: 4
        ),
        facts: [
            .init(title: "Millésime", value: "2022", id: "vintage"),
            .init(title: "Région", value: "Loire", id: "region"),
            .init(title: "Cépages", value: "Sauvignon Blanc", isWide: true, id: "grapes"),
        ]
    )
    content.consumption = .init(
        facts: [
            .init(title: "Consommé le", value: "14 avr. 2024", id: "consumed"),
            .init(title: "Avec", value: "Jean, Marie", id: "contacts"),
        ],
        rating: 4,
        tastingNotes: "Très frais, belle minéralité"
    )
    content.recommendation = .init(recommenderName: "Marie", comment: "Parfait sur des huîtres.")
    content.timeline = WineTimeline.Step.previewTasted
    return NavigationStack {
        WineDetailPage(content: content)
    }
}
