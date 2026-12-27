import SwiftUI

/// Moving a bottle, on one page: the cellar in small, slot by slot. A tap on a slot moves the
/// bottle there and it is over, a tap on another bottle trades their places. Opened from a
/// free slot, it reads the other way: a tap on a bottle puts it there.
struct BottleMovePage: View {
    let content: Content
    @Binding var freeOnly: Bool
    @Binding var search: String
    @Binding var isSearching: Bool
    let onAction: (Action) -> Void

    struct Content: Equatable {
        var cellars: [CellarSummary] = []
        /// The cellar shown, nil until the household's are known.
        var cellar: CellarSummary?
        let route: MoveRoute
        /// Nil while it is read.
        var grid: MoveGrid?
        /// What the filter leaves of the grid.
        var rows: [MoveGrid.Row] = []
        /// The bottles of a cellar without slots, by kind.
        var kinds: [MoveGrid.LooseKind] = []
        /// The cases beside the slots, when one of their bottles can be moved.
        var cases: [MoveGrid.LooseWine] = []
        /// The bottle being moved.
        var ringedBottleId: String?
        /// The slot the cellar opens on.
        var focus: GridSlot?
        /// A free slot looks for its bottle, rather than a bottle for its place.
        var isFilling = false
        /// That slot, when the cellar shown is its own.
        var target: GridSlot?
        /// The cellar shown keeps no slots and takes the bottle whole.
        var canStore = false
        var state = MoveHeader.State.choosing
        var flight: MoveFlight?
        var taken: Taken?
        var loadFailed = false

        /// The slot chosen was taken meanwhile, by this bottle.
        struct Taken: Equatable {
            let slot: GridSlot
            let title: String
            let subtitle: String?
        }
    }

    enum Action {
        case show(cellarId: String?)
        case tap(GridSlot)
        /// A bottle without a slot goes to the free one.
        case take(MoveBottle)
        /// The bottle goes into the cellar without slots.
        case store
        case undo
        case exchange
        case dismissTaken
        case scan
        case retry
        case close
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = 0
    @State private var viewport: CGFloat = 0
    @State private var chrome: CGFloat = 130
    /// The sheet's height, kept while a move is shown: it is about to close.
    @State private var restingHeight: CGFloat = 480
    @State private var position = ScrollPosition(edge: .top)
    /// The cellar already scrolled to its slot.
    @State private var opened: String?
    @State private var offsets = MoveRowOffsets()
    /// The last flight that is over.
    @State private var landed: UUID?
    @State private var shakes: CGFloat = 0

    private var isMoving: Bool { content.state != .choosing }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                MoveHeader(
                    route: content.route, state: content.state,
                    onClose: { onAction(.close) }, onUndo: { onAction(.undo) }
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                if content.cellars.count > 1 {
                    CellarStrip(
                        cellars: content.cellars,
                        selection: Binding { content.cellar?.id } set: { onAction(.show(cellarId: $0)) },
                        offersAll: false
                    )
                }
                tools
            }
            .padding(.top, 18)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { chrome = $0 }
            cellar
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .background(Color.moveSheet)
        .onChange(of: height, initial: true) { _, height in
            if !isMoving { restingHeight = height }
        }
        .presentationDetents(isSearching ? [.large] : [.height(restingHeight)])
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
        .interactiveDismissDisabled(isMoving)
        .sensoryFeedback(.impact(weight: .medium), trigger: content.flight?.id) { $1 != nil }
        .sensoryFeedback(.error, trigger: content.taken) { $1 != nil }
        .onChange(of: content.taken) { _, taken in
            guard taken != nil, !reduceMotion else { return }
            withAnimation(.linear(duration: 0.4)) { shakes += 1 }
        }
        .onChange(of: freeOnly) { landed = content.flight?.id }
        .onChange(of: search) { landed = content.flight?.id }
    }

    // MARK: - Tools

    /// The free slots alone, or the scan when the slot is already chosen; and the search.
    @ViewBuilder
    private var tools: some View {
        if content.cellar?.isOpen == true, !content.isFilling {
            Color.clear.frame(height: 10)
        } else {
            HStack(spacing: 8) {
                if isSearching {
                    CaveSearchField(prompt: prompt, text: $search, identifier: "slot-search") {
                        withAnimation(.snappy) { isSearching = false }
                    }
                } else {
                    if content.isFilling {
                        Button { onAction(.scan) } label: {
                            Label("Scanner une étiquette", systemImage: "viewfinder")
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("free-slot-scan")
                        Spacer(minLength: 0)
                    } else {
                        CaveToolsLine(slots: freeSlots, freeOnly: $freeOnly)
                    }
                    Button { withAnimation(.snappy) { isSearching = true } } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, -11)
                    .accessibilityLabel(Text("Rechercher"))
                    .accessibilityIdentifier("slot-search-open")
                }
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 44)
            .allowsHitTesting(!isMoving)
        }
    }

    private var freeSlots: CellarPage.Rails.FreeSlots {
        guard let grid = content.grid else { return .uncounted }
        return grid.freeCount == 0 ? .full : .count(grid.freeCount)
    }

    private var prompt: LocalizedStringKey {
        content.cellar?.isOpen == true ? "Vin, domaine" : "Vin, domaine ou place (A1)"
    }

    // MARK: - The cellar

    @ViewBuilder
    private var cellar: some View {
        if let grid = content.grid, width > 0 {
            ScrollView {
                Group {
                    if grid.cellar.isOpen { kinds } else { rows(of: grid) }
                }
                .modifier(MoveShake(count: shakes))
                .padding(.bottom, Self.bottom)
            }
            .scrollPosition($position)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.immediately)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { viewport = $0 }
            .onChange(of: opening, initial: true) { _, opening in open(opening, in: grid) }
            .overlay {
                if !search.isEmpty, content.rows.isEmpty, content.kinds.isEmpty, content.cases.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
        } else if content.loadFailed {
            // Nothing shows, and a pull tries again.
            PullToRefreshSpace()
                .pullToRefresh { onAction(.retry) }
        } else if let cellar = content.cellar, !cellar.isOpen, width > 0 {
            MoveSkeleton(rows: min(cellar.rows, 8), cols: cellar.cols, width: width)
        } else {
            LoadingStateView()
        }
    }

    private func rows(of grid: MoveGrid) -> some View {
        let layout = MoveLayout(width: width, cols: grid.cols)
        let shelf = content.cases.isEmpty ? 0 : MoveLayout.shelf.shelfHeight
        return LazyVStack(alignment: .leading, spacing: 0) {
            if !content.cases.isEmpty {
                MoveLooseShelf(
                    title: Text("Caisses"), identifier: "move-cases", wines: content.cases,
                    ringedBottleId: content.ringedBottleId, onTake: { onAction(.take($0)) }
                )
            }
            ForEach(content.rows) { row in
                let key = rowKey(row, in: grid)
                MoveRowShelf(
                    row: row, key: key, layout: layout, width: width,
                    centered: isFiltered ? nil : content.focus?.col, offsets: offsets
                ) { slot in
                    cell(slot, in: grid, layout: layout)
                }
                .id(key)
            }
        }
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                flights(in: grid, layout: layout, below: shelf)
                takenAnchor(in: grid, layout: layout, below: shelf)
            }
        }
        .padding(.top, MoveLayout.top)
    }

    @ViewBuilder
    private func cell(_ slot: GridSlot, in grid: MoveGrid, layout: MoveLayout) -> some View {
        // A slot shows free until its bottle lands.
        let bottle = airborne?.legs.contains { $0.to == slot } == true ? nil : grid.slots[slot]
        let isTarget = content.isFilling && slot == content.target && bottle == nil
        let thumbnail = ZStack {
            if let bottle {
                MoveThumbnail(
                    content: .bottle(bottle.look), column: slot.column, size: layout.cell,
                    ring: bottle.id == content.ringedBottleId ? .moved : nil
                )
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            } else {
                MoveThumbnail(
                    content: .free, column: slot.column, size: layout.cell, ring: isTarget ? .target : nil
                )
            }
        }
        // A bottle coming from elsewhere has no way to show: it settles in its slot.
        .animation(content.flight == nil && !reduceMotion ? .snappy(duration: 0.32) : nil, value: bottle?.id)
        .opacity(content.isFilling && bottle == nil && !isTarget && airborne == nil ? 0.4 : 1)

        if content.isFilling && bottle == nil {
            thumbnail
                .accessibilityHidden(true)
        } else {
            Button { onAction(.tap(slot)) } label: { thumbnail }
                .buttonStyle(MovePressStyle())
                .allowsHitTesting(!isMoving)
                .accessibilityLabel(Text(verbatim: spoken(slot, holding: bottle)))
                .accessibilityAddTraits(bottle?.id == content.ringedBottleId && bottle != nil ? .isSelected : [])
                .accessibilityIdentifier("move-\(slot.position)")
        }
    }

    private func spoken(_ slot: GridSlot, holding bottle: MoveBottle?) -> String {
        guard let bottle else { return String(localized: "Emplacement libre \(slot.label)") }
        return [slot.label, bottle.look.title, bottle.look.subtitle].compactMap(\.self).joined(separator: ", ")
    }

    private var kinds: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if content.canStore, let cellar = content.cellar {
                OpenCellarCard(cellarName: cellar.displayName) { onAction(.store) }
                    .padding(.horizontal, 20)
                    .padding(.bottom, Self.cardGap)
            }
            ForEach(content.kinds) { kind in
                MoveLooseShelf(
                    title: Text(verbatim: kind.title), identifier: "move-kind-\(kind.id)", wines: kind.wines,
                    ringedBottleId: content.ringedBottleId,
                    onTake: content.isFilling && !isMoving ? { onAction(.take($0)) } : nil
                )
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Flights

    /// The flight still in the air.
    private var airborne: MoveFlight? {
        guard !reduceMotion, let flight = content.flight, flight.id != landed else { return nil }
        return flight
    }

    @ViewBuilder
    private func flights(in grid: MoveGrid, layout: MoveLayout, below shelf: CGFloat) -> some View {
        if let airborne {
            ForEach(airborne.legs, id: \.bottle.id) { leg in
                if let from = origin(of: leg.from, in: grid, layout: layout, below: shelf),
                   let to = origin(of: leg.to, in: grid, layout: layout, below: shelf) {
                    MovingThumbnail(
                        bottle: leg.bottle, size: layout.cell, from: from, to: to, isLeading: leg.isLeading
                    ) {
                        if leg.isLeading { landed = airborne.id }
                    }
                    .zIndex(leg.isLeading ? 1 : 0)
                }
            }
            .id(airborne.id)
        }
    }

    /// Where a slot is drawn, its row scrolled as it is.
    private func origin(of slot: GridSlot, in grid: MoveGrid, layout: MoveLayout, below shelf: CGFloat) -> CGPoint? {
        guard let line = content.rows.firstIndex(where: { $0.row == slot.row }),
              let index = content.rows[line].slots.firstIndex(of: slot) else { return nil }
        return CGPoint(
            x: layout.x(index) - (offsets.byRow[rowKey(content.rows[line], in: grid)] ?? 0),
            y: shelf + CGFloat(line) * layout.pitch + MoveLayout.ringSpace
        )
    }

    @ViewBuilder
    private func takenAnchor(in grid: MoveGrid, layout: MoveLayout, below shelf: CGFloat) -> some View {
        if let taken = content.taken, let origin = origin(of: taken.slot, in: grid, layout: layout, below: shelf) {
            Color.clear
                .frame(width: layout.cell.width, height: layout.cell.height)
                .popover(isPresented: Binding { content.taken != nil } set: { if !$0 { onAction(.dismissTaken) } }) {
                    MoveTakenBubble(title: taken.title, subtitle: taken.subtitle) { onAction(.exchange) }
                        .presentationCompactAdaptation(.popover)
                }
                .offset(x: origin.x, y: origin.y)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Heights and scrolling

    private static let bottom: CGFloat = 10
    private static let cardGap: CGFloat = 18

    private var isFiltered: Bool { freeOnly || !search.isEmpty }

    private func rowKey(_ row: MoveGrid.Row, in grid: MoveGrid) -> String {
        "\(grid.cellar.id)-\(freeOnly)-\(search)-\(row.row)"
    }

    /// The whole sheet, as tall as the cellar with nothing filtered: checking a box never
    /// moves its top edge. Past the screen's height, the sheet stops and the rows scroll.
    private var height: CGFloat {
        guard let cellar = content.cellar, width > 0 else { return restingHeight }
        let content: CGFloat
        if cellar.isOpen {
            guard let grid = self.content.grid else { return restingHeight }
            let shelves = CGFloat(grid.looseKinds().count) * MoveLayout.shelf.shelfHeight
            content = 4 + shelves + (self.content.canStore ? OpenCellarCard.height + Self.cardGap : 0)
        } else {
            let layout = MoveLayout(width: width, cols: cellar.cols)
            let cases = self.content.isFilling && self.content.grid?.loose.isEmpty == false
            content = MoveLayout.top + layout.height(rows: min(cellar.rows, 26)) - (layout.pitch - layout.cell.height - 8)
                + (cases ? MoveLayout.shelf.shelfHeight : 0)
        }
        return max(300, chrome + content + Self.bottom)
    }

    private struct Opening: Equatable {
        let cellar: String?
        let isFiltered: Bool
        let viewport: CGFloat
    }

    private var opening: Opening {
        Opening(cellar: content.grid?.cellar.id, isFiltered: isFiltered, viewport: viewport)
    }

    /// A tall cellar opens on the bottle, or on the slot to fill, in the middle.
    private func open(_ opening: Opening, in grid: MoveGrid) {
        guard opening.viewport > 0, !isMoving else { return }
        if opening.isFiltered {
            if opened != nil { position.scrollTo(edge: .top) }
            opened = nil
            return
        }
        guard opened != opening.cellar else { return }
        opened = opening.cellar
        guard let row = content.focus?.row, !grid.cellar.isOpen else { return position.scrollTo(edge: .top) }
        let layout = MoveLayout(width: width, cols: grid.cols)
        let shelf = content.cases.isEmpty ? 0 : MoveLayout.shelf.shelfHeight
        let whole = MoveLayout.top + shelf + layout.height(rows: grid.rows) + Self.bottom
        let middle = MoveLayout.top + shelf + layout.height(rows: row) + layout.cell.height / 2
        position.scrollTo(y: min(max(0, middle - opening.viewport / 2), max(0, whole - opening.viewport)))
    }
}

/// The slots at their final size while the cellar is read.
private struct MoveSkeleton: View {
    let rows: Int
    let cols: Int
    let width: CGFloat

    @State private var isDim = false

    var body: some View {
        let layout = MoveLayout(width: width, cols: cols)
        VStack(alignment: .leading, spacing: 19) {
            ForEach(0 ..< rows, id: \.self) { _ in
                HStack(spacing: MoveLayout.gap) {
                    ForEach(0 ..< min(cols, 9), id: \.self) { _ in
                        RoundedRectangle(cornerRadius: MoveThumbnail.radius, style: .continuous)
                            .fill(Color(.secondarySystemFill))
                            .frame(width: layout.cell.width, height: layout.cell.height)
                    }
                }
            }
        }
        .padding(.leading, MoveLayout.margin)
        .padding(.top, MoveLayout.top + MoveLayout.ringSpace)
        .frame(width: width, alignment: .leading)
        .opacity(isDim ? 0.45 : 1)
        .onAppear { withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { isDim = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Chargement de la cave..."))
    }
}

/// Who stands in the slot chosen, and the exchange that puts the bottle there all the same.
private struct MoveTakenBubble: View {
    let title: String
    let subtitle: String?
    let onExchange: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.subheadline.weight(.semibold))
                if let subtitle {
                    Text(verbatim: subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            Button("Échanger", action: onExchange)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .fontWeight(.semibold)
                .fixedSize()
                .accessibilityIdentifier("move-exchange")
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: 326)
    }
}

#Preview("Choosing") {
    @Previewable @State var freeOnly = false
    @Previewable @State var search = ""
    @Previewable @State var isSearching = false
    let grid = MoveGrid.previewSingle
    Color(.systemBackground).sheet(isPresented: .constant(true)) {
        BottleMovePage(
            content: .init(
                cellars: grid.cellars, cellar: grid.cellar,
                route: MoveRoute(from: .init(slot: .at("A01")), to: .init(slot: .open)),
                grid: grid, rows: grid.shownRows(freeOnly: freeOnly, search: search),
                ringedBottleId: MoveGrid.previewBottle.id, focus: GridSlot(row: 0, col: 0)
            ),
            freeOnly: $freeOnly, search: $search, isSearching: $isSearching, onAction: { _ in }
        )
    }
}

#Preview("Filling free slot") {
    @Previewable @State var freeOnly = false
    @Previewable @State var search = ""
    @Previewable @State var isSearching = false
    let grid = MoveGrid.previewBas
    Color(.systemBackground).sheet(isPresented: .constant(true)) {
        BottleMovePage(
            content: .init(
                cellars: grid.cellars, cellar: grid.cellar,
                route: MoveRoute(
                    from: .init(cellar: .init(id: "bas", name: "Cave du bas"), slot: .open),
                    to: .init(slot: .at("C01"))
                ),
                grid: grid, rows: grid.shownRows(),
                focus: GridSlot(row: 2, col: 0), isFilling: true, target: GridSlot(row: 2, col: 0)
            ),
            freeOnly: $freeOnly, search: $search, isSearching: $isSearching, onAction: { _ in }
        )
    }
}

#Preview("Open cellar") {
    @Previewable @State var freeOnly = false
    @Previewable @State var search = ""
    @Previewable @State var isSearching = false
    let grid = MoveGrid.previewCupboard
    Color(.systemBackground).sheet(isPresented: .constant(true)) {
        BottleMovePage(
            content: .init(
                cellars: grid.cellars, cellar: grid.cellar,
                route: MoveRoute(
                    from: .init(cellar: .init(id: "bas", name: "Cave du bas"), slot: .at("A01")),
                    to: .init(cellar: .init(id: "placard", name: "Placard"))
                ),
                grid: grid, kinds: grid.looseKinds(), canStore: true
            ),
            freeOnly: $freeOnly, search: $search, isSearching: $isSearching, onAction: { _ in }
        )
    }
}

#Preview("Loading") {
    Color(.systemBackground).sheet(isPresented: .constant(true)) {
        BottleMovePage(
            content: .init(
                cellars: [CellarSummary.previews[0]], cellar: CellarSummary.previews[0],
                route: MoveRoute(from: .init(slot: .at("A01")), to: .init(slot: .open))
            ),
            freeOnly: .constant(false), search: .constant(""), isSearching: .constant(false), onAction: { _ in }
        )
    }
}
