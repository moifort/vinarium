import SwiftUI

/// One drink’s page: the bottle standing in its landscape up under the toolbar,
/// then a sheet rising over the landscape's foot with the wine's name in a serif,
/// the domain and the vintage, its colour and region. The cellar and tasting place
/// precede the history and facts. Comments and missing details close the sheet. While the
/// bottle is in the cellar, "Sortir de la cave" and the move stay at the foot of the
/// screen. Only what is known is drawn. Pure and previewable: the screen owns the
/// sheets and the calls, the page says what was tapped.
struct WineDetailPage: View {
    let content: Content
    var onAction: (Action) -> Void = { _ in }
    var onRefresh: () async -> Void = {}
    /// Sends a draft: a new message, or one of the viewer's own rewritten; nil
    /// text deletes it. True once the server took it.
    var onSaveComment: (CommentDraft, String?) async -> Bool = { _, _ in false }

    /// What the composer writes: a message at the end of the thread, or one of
    /// the viewer's own, picked by a tap on its bubble.
    enum CommentDraft: Hashable {
        case new
        case edit(String)
    }

    /// Where to scroll once a draft was sent: the message it left, or the end.
    private struct CommentReveal: Equatable {
        let commentID: String?
        let id = UUID()
    }

    @State private var draft: CommentDraft?
    @State private var reveal: CommentReveal?
    /// The star under the finger while it slides across the hero rating.
    @State private var draggedStars: Int?

    /// The landscape's height, status bar included.
    nonisolated static let heroHeight: CGFloat = 419

    enum Action {
        case removeFromCellar
        case rate(Int)
        case move
        case edit
        case showLocation
        case editLocation
        case editRecommendation
        case addPeople(WinePeopleSheet.Target)
        case addAttachment
        case openAttachment(BeverageAttachment)
        case deleteAttachment(BeverageAttachment)
    }

    private var showsDock: Bool { content.hero.isInCellar && content.phase == .loaded }

    var body: some View {
        ScrollViewReader { proxy in
            page
                .task(id: content.addedAttachmentID) {
                    guard let id = content.addedAttachmentID else { return }
                    // Let the expanded timeline measure its new row before scrolling.
                    do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
                    withAnimation(.smooth) { proxy.scrollTo(id, anchor: .center) }
                }
                .onChange(of: reveal) {
                    guard let reveal else { return }
                    withAnimation(.smooth) {
                        if let id = reveal.commentID, content.comments.contains(where: { $0.id == id }) {
                            proxy.scrollTo(id, anchor: .center)
                        } else {
                            proxy.scrollTo(Self.threadEnd, anchor: .bottom)
                        }
                    }
                }
                .task(id: draft) {
                    guard let draft else { return }
                    // Let the keyboard and composer settle before aligning the thread.
                    do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
                    withAnimation(.smooth) {
                        switch draft {
                        case .new: proxy.scrollTo(Self.threadEnd, anchor: .bottom)
                        case .edit(let id): proxy.scrollTo(id, anchor: .bottom)
                        }
                    }
                }
        }
    }

    private static let threadEnd = "comment-end"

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
                    case .hydrating:
                        details
                            .allowsHitTesting(false)
                    case .loaded:
                        details
                            .transition(.opacity.combined(with: .offset(y: 12)))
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
            if let draft {
                WineCommentComposer(
                    current: content.text(of: draft),
                    onCancel: { self.draft = nil }
                ) { text in
                    guard await onSaveComment(draft, text) else { return false }
                    self.draft = nil
                    reveal = switch draft {
                    case .new: CommentReveal(commentID: nil)
                    case .edit(let id): CommentReveal(commentID: text == nil ? nil : id)
                    }
                    return true
                }
                .id(draft)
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
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Color(hex: 0x1C1C1E), in: .circle)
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
        if content.hero.isFavorite || content.hero.isInCellar || (content.hero.rating ?? 0) > 0 {
            HStack(spacing: 12) {
                if content.hero.isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(light: 0xC92245, dark: 0xFF5169))
                        .accessibilityLabel("Favori")
                        .accessibilityIdentifier("hero-favorite")
                    Rectangle()
                        .fill(Color(.systemGray3))
                        .frame(width: 1, height: 16)
                        .accessibilityHidden(true)
                }
                rating
            }
            .frame(minHeight: 30)
            .padding(.top, 12)
        }
    }

    /// Wherever they show, the stars set or change the rating with a tap or a slide;
    /// a tap on the current star clears it. A rating alone records no tasting: the
    /// wine stays out of the drunk bottles.
    private var rating: some View {
        let saved = content.hero.rating ?? 0
        let stars = draggedStars ?? saved
        return HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= stars ? "star.fill" : "star")
                    .font(.system(size: 15))
                    .foregroundStyle(star <= stars ? AnyShapeStyle(.yellow) : AnyShapeStyle(.secondary))
                    .frame(width: 26, height: 30)
            }
        }
        .starRatingInput(
            rating: saved,
            onPreview: { draggedStars = $0 },
            onCommit: { onAction(.rate($0)) }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Note : \(stars) sur \(5)"))
        .accessibilityIdentifier("hero-rating")
        .allowsHitTesting(content.phase == .loaded)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if stars < 5 { onAction(.rate(stars + 1)) }
            case .decrement: if stars > 0 { onAction(.rate(stars - 1)) }
            @unknown default: break
            }
        }
    }

    // MARK: - Details

    /// Everything under the title, once the wine has answered.
    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            WineQuickActions(placement: .summary, content: content, onAction: onAction)
            if !content.timeline.isEmpty || !content.attachments.isEmpty {
                WineTimeline(
                    steps: content.timeline,
                    companions: content.consumption?.contacts ?? [],
                    onEditCompany: { onAction(.addPeople(.company)) },
                    attachments: content.attachments,
                    addedAttachmentID: content.addedAttachmentID,
                    canAttach: content.canAttach,
                    onOpen: { onAction(.openAttachment($0)) },
                    onDelete: { onAction(.deleteAttachment($0)) }
                )
            }
            block("Informations", detail: content.canEdit ? "modifier" : nil, action: { onAction(.edit) }) {
                WineFactList(facts: content.facts)
            }
            comments
            Color.clear.frame(height: 1).id(Self.threadEnd)
            WineQuickActions(content: content, onAction: onAction)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The comment button opens an empty composer under the thread, whoever
    /// owns the bottle: every housemate who sees it may write.
    private func showComment() {
        if draft == nil { draft = .new }
    }

    /// The recommendation first, then every message by day, oldest first. A tap
    /// on one of the viewer's own bubbles rewrites it.
    @ViewBuilder private var comments: some View {
        if content.phase == .loaded || content.recommendation != nil || !content.comments.isEmpty {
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
                    ForEach(content.commentDays, id: \.day) { day in
                        Text(verbatim: Self.dayLabel(day.day))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 4)
                        ForEach(day.comments) { comment in
                            message(comment)
                        }
                    }
                    if content.recommendation == nil, content.comments.isEmpty {
                        emptyThread
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    private func message(_ comment: WineComment) -> some View {
        VStack(alignment: comment.isMine ? .trailing : .leading, spacing: 2) {
            MessageBubble(
                text: comment.text,
                isMine: comment.isMine,
                sender: comment.authorName ?? content.ownerName,
                action: comment.isMine && draft == nil ? { draft = .edit(comment.id) } : nil
            )
            .opacity(draft == .edit(comment.id) ? 0.4 : 1)
            if comment.isEdited {
                Text("Modifié")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(comment.isMine ? .trailing : .leading, comment.isMine ? 6 : 48)
            }
        }
        .frame(maxWidth: .infinity, alignment: comment.isMine ? .trailing : .leading)
        .accessibilityIdentifier("wine-comment")
        .id(comment.id)
    }

    private var emptyThread: some View {
        VStack(spacing: 8) {
            Image(systemName: "text.bubble")
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text("Aucun commentaire")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }

    /// "Aujourd'hui", "Hier", then the full date: "3 mars 2025".
    private static func dayLabel(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return String(localized: "Aujourd’hui") }
        if calendar.isDateInYesterday(day) { return String(localized: "Hier") }
        return day.formatted(.dateTime.day().month(.wide).year())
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
        var hero: Hero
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
        /// The thread under the sheet, oldest first.
        var comments: [WineComment] = []
        var ownerName: String?
        var attachments: [BeverageAttachment] = []
        /// A housemate can edit their own tasting but not the bottle or its files.
        var canEdit = false
        var addedAttachmentID: String?
        var giver: TastingCompanion?
        var canAttach = false
        var isUploadingAttachment = false

        func people(for target: WinePeopleSheet.Target) -> [TastingCompanion] {
            switch target {
            case .giver: giver.map { [$0] } ?? []
            case .company: consumption?.contacts ?? []
            }
        }

        func text(of draft: CommentDraft) -> String? {
            guard case .edit(let id) = draft else { return nil }
            return comments.first { $0.id == id }?.text
        }

        /// The thread cut by day, each day's messages oldest first.
        var commentDays: [(day: Date, comments: [WineComment])] {
            let calendar = Calendar.current
            var days: [(day: Date, comments: [WineComment])] = []
            for comment in comments.sorted(by: { $0.createdAt < $1.createdAt }) {
                let day = calendar.startOfDay(for: comment.createdAt)
                if days.last?.day == day {
                    days[days.count - 1].comments.append(comment)
                } else {
                    days.append((day, [comment]))
                }
            }
            return days
        }

        var hasLocation: Bool { (latitude != nil && longitude != nil) || placeName?.isEmpty == false }

        enum Phase {
            case loading, hydrating, failed, loaded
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
            var rating: Int?
            var isFavorite = false
        }

        struct Slot {
            let position: String
            /// "En cave depuis 3 mois".
            var status: String?
            var cellarName: String?
            var grid: CellarStockRow.Grid?
        }

        struct Consumption {
            var date: Date?
            var contacts: [TastingCompanion] = []
        }

        struct Recommendation {
            let recommenderName: String?
            var thumbnail: Data? = nil
            var person: TastingCompanion? {
                recommenderName.map { .init(name: $0, thumbnail: thumbnail) }
            }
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
        rating: 4,
        isFavorite: true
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
        comments: WineComment.previewThread,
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
    content.consumption = .init(contacts: [.init(name: "Jean"), .init(name: "Marie")])
    content.recommendation = .init(recommenderName: "Marie", comment: "Parfait sur des huîtres.")
    content.timeline = WineTimeline.Step.previewTasted
    return NavigationStack {
        WineDetailPage(content: content)
    }
}

#Preview("No comment") {
    var content = WineDetailPage.Content.preview
    content.comments = []
    return NavigationStack {
        WineDetailPage(content: content)
    }
}

extension WineComment {
    /// Marie's word when the bottle came in, then the viewer's own, rewritten.
    static let previewThread: [WineComment] = {
        let day: (Int, Int, Int) -> Date = { y, m, d in
            Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d, hour: 19)) ?? .now
        }
        return [
            WineComment(
                id: "c1", text: "Garde-le pour un gigot d’agneau, il est superbe.",
                createdAt: day(2025, 3, 3), updatedAt: day(2025, 3, 3), isMine: false, authorName: "Marie"
            ),
            WineComment(
                id: "c2", text: "Acheté chez Lavinia pour les 40 ans de Paul. À carafer deux heures avant.",
                createdAt: day(2026, 12, 14), updatedAt: day(2026, 12, 15), isMine: true, authorName: nil
            ),
        ]
    }()
}
