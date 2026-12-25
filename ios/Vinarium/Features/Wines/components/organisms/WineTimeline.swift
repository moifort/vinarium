import SwiftUI

/// The bottle's life under its "Historique" title. Folded, it is a compact strip across
/// the width: up to four discs on a pink thread, each with a short word and a short date
/// under it, the present (today in the cellar, or how the bottle ended) on a disc filled
/// with the wine's colour, its words in the plain ink of the others. A bottle still to
/// open ends on its drinking window, a glass with its two years, ringed by how much of
/// the window has gone, on a dotted thread from today; it takes the place of the latest
/// move. "Voir plus" unfolds it in place into the full story, one row per step with its
/// day on the trailing edge and its detail under it, ending on the window's one line:
/// "Dégustation" and how long is left. A bottle that left closes on the same glass, named
/// "Garde", with the years alone and no arc. The strip fades out, the
/// section grows smoothly and the story fades in, the discs never travelling; folding
/// runs the same way back. A tap on a disc of the strip unfolds it too and lights that
/// step's row a moment. A history of one or two steps (the window counted) has nothing
/// to fold: it stays unfolded, under a plain title, with no "Voir plus". A bottle that
/// ends tasted clinks two glasses on its present disc (`ToastingGlass`) as it comes on
/// screen and on a tap. Pure: the screen words the steps.
struct WineTimeline: View {
    let steps: [Step]
    var companions: [TastingCompanion] = []
    var onEditCompany: () -> Void = {}
    var attachments: [BeverageAttachment] = []
    var addedAttachmentID: String?
    var canAttach = false
    var onOpen: (BeverageAttachment) -> Void = { _ in }
    var onDelete: (BeverageAttachment) -> Void = { _ in }

    @State private var isExpanded = false
    /// The step whose row lights up after a tap on its disc.
    @State private var lit: String?
    /// Bumped per step by a tap that selects its disc, to play its symbol's effect again.
    @State private var replays: [String: Int] = [:]
    /// The two layouts' heights, so the section grows from one to the other while both
    /// stay laid out and only their opacities cross.
    @State private var stripHeight: CGFloat = 0
    @State private var storyHeight: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Step: Identifiable {
        let id: String
        let symbol: String
        /// Already localised: "Entrée en cave".
        let title: String
        /// The word under the disc on the strip, "Entrée"; the title when nil.
        var short: String?
        var occurredAt: Date?
        var attachments: [BeverageAttachment] = []
        /// The full day, on the trailing edge of the unfolded row: "4 oct 2026".
        var date: String?
        /// The day under the disc on the strip: "4 oct".
        var shortDate: String?
        /// What the unfolded row says under its title: "Valeur 250 €".
        var detail: String?
        /// The cellar position badge(s) shown under the title for placements, moves, and exits.
        var slot: Slot?
        var state: State = .past

        /// The date read out, its month whole.
        var spokenDate: String? { occurredAt?.spokenDay ?? date }

        enum Slot: Equatable {
            case single(Stop)
            case move(from: Stop, to: Stop)
        }

        /// A place the bottle stood in, and its cellar when the slot alone would leave it
        /// in doubt.
        struct Stop: Equatable, ExpressibleByStringLiteral {
            let place: BottlePlace
            var cellar: MovementCellar?

            init(place: BottlePlace, cellar: MovementCellar? = nil) {
                self.place = place
                self.cellar = cellar
            }

            init(stringLiteral value: String) { self.init(place: .slot(value)) }

            /// The cellar to draw before the slot; one without slots is already named.
            var namedCellar: MovementCellar? {
                if case .slot = place { cellar } else { nil }
            }

            /// "Garage A1", or the slot alone.
            var text: String {
                [namedCellar?.name, place.text].compactMap(\.self).joined(separator: " ")
            }

            /// Where a move inside one cellar ends: the cellar was just named.
            func arriving(from start: Stop) -> Stop {
                guard let cellar = namedCellar, let left = start.cellar, cellar.isSame(as: left) else { return self }
                return Stop(place: place)
            }
        }

        enum State: Equatable {
            case past
            case current
            /// The drinking window ahead; how much of it has gone, from 0 to 1, when both
            /// its years are known.
            case window(progress: Double?)
        }

        var isWindow: Bool {
            if case .window = state { true } else { false }
        }
    }

    private static let disc: CGFloat = 38
    /// How many steps make a history short enough to show whole, with nothing to fold.
    private static let maxFixedLength = 2

    /// A short history shown unfolded for good, the title no longer a button.
    private var isFixed: Bool { steps.count <= Self.maxFixedLength }
    private var showsStory: Bool { isFixed || isExpanded }
    /// How many steps the strip shows at most.
    private static let stripLength = 4

    /// The strip: what happened, the first step and the latest ones, then the drinking
    /// window in place of the latest move.
    private var strip: [Step] {
        let happened = steps.filter { !$0.isWindow }
        var strip = happened.count > Self.stripLength
            ? [happened[0]] + happened.suffix(Self.stripLength - 1)
            : happened
        guard let window = steps.first(where: \.isWindow) else { return strip }
        if strip.count == Self.stripLength { strip.remove(at: strip.count - 2) }
        return strip + [window]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isFixed {
                unfolded
                    .padding(.top, 5)
            } else {
                stage
                    .padding(.top, 5)
            }
        }
        .onChange(of: addedAttachmentID) {
            if addedAttachmentID != nil { isExpanded = true }
        }
        .padding(.top, 12)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Stage

    /// Both layouts stay laid out on top of each other; the leaving one fades out at
    /// once, the coming one fades in once it is nearly gone, while the height eases from
    /// one to the other. Every change rides on `isExpanded`, so a tap halfway turns back
    /// from where it is.
    private var stage: some View {
        let measured = stripHeight > 0 && storyHeight > 0
        return ZStack(alignment: .top) {
            folded
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { stripHeight = $0 }
                .opacity(isExpanded ? 0 : 1)
                .animation(fade(in: !isExpanded), value: isExpanded)
                .allowsHitTesting(!isExpanded)
                .accessibilityHidden(isExpanded)
            unfolded
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { storyHeight = $0 }
                .opacity(isExpanded ? 1 : 0)
                .animation(fade(in: isExpanded), value: isExpanded)
                .allowsHitTesting(isExpanded)
                .accessibilityHidden(!isExpanded)
        }
        .frame(
            height: measured ? (isExpanded ? storyHeight : stripHeight) : nil,
            alignment: .top
        )
        // Cut above and below only: the present's ring and glow spill past the sides.
        .mask { Rectangle().padding(.horizontal, -24) }
        .animation(reduceMotion ? nil : .timingCurve(0.37, 0, 0.2, 1, duration: 0.39), value: isExpanded)
    }

    private func fade(in coming: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        return coming ? .easeOut(duration: 0.25).delay(0.15) : .easeIn(duration: 0.14)
    }

    private func toggle(lighting step: String? = nil) {
        isExpanded.toggle()
        guard let step, isExpanded else {
            lit = nil
            return
        }
        // The row lights once the story is in, then dims; a later tap takes over.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 400))
            guard isExpanded else { return }
            withAnimation(.easeOut(duration: 0.25)) { lit = step }
            // The present already played as the story came in.
            if steps.first(where: { $0.id == step })?.state != .current {
                replays[step, default: 0] &+= 1
            }
            try? await Task.sleep(for: .milliseconds(700))
            guard lit == step else { return }
            withAnimation(.easeOut(duration: 0.4)) { lit = nil }
        }
    }

    // MARK: - Header

    private var foldLabel: LocalizedStringKey { isExpanded ? "Voir moins" : "Voir plus" }

    private var title: some View {
        Text("Historique")
            .font(.system(size: 19, weight: .semibold))
            .tracking(-0.5)
            .foregroundStyle(.primary)
    }

    private var attachmentBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: "paperclip")
            Text(verbatim: String(attachments.count))
        }
        .font(.system(size: 12.5, weight: .semibold))
        .foregroundStyle(Self.attachmentInk)
        .padding(.horizontal, 7)
        .frame(height: 22)
        .background(Self.attachmentGround, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Pièces jointes"))
        .accessibilityValue(Text(verbatim: String(attachments.count)))
    }

    private var header: some View {
        HStack(spacing: 8) {
            title.accessibilityAddTraits(.isHeader)
            if !showsStory && !attachments.isEmpty {
                attachmentBadge
            }
            Spacer(minLength: 0)
            if !isFixed {
                Button { toggle() } label: {
                    HStack(spacing: 4) {
                        Text(foldLabel)
                            .contentTransition(.opacity)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    .font(.system(size: 15, weight: .medium))
                    .tracking(-0.28)
                    .foregroundStyle(Color.wineInk)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: isExpanded)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wine-history-fold")
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(minHeight: 44)
    }

    // MARK: - Folded

    /// The discs spread across the width, the first and the last a column's half from
    /// the edges, the thread running between their centres.
    private var folded: some View {
        let strip = strip
        let count = CGFloat(strip.count)
        let windowed = strip.last?.isWindow == true
        return HStack(alignment: .top, spacing: 0) {
            ForEach(strip) { step in
                milestone(step)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) {
            if strip.count > 1 {
                // From the first disc's centre to the present's, then dotted on to the window.
                GeometryReader { proxy in
                    let column = proxy.size.width / count
                    let present = windowed ? count - 2 : count - 1
                    ZStack(alignment: .topLeading) {
                        if present > 0 {
                            LinearGradient(colors: [thread.0, thread.1], startPoint: .leading, endPoint: .trailing)
                                .frame(width: column * present, height: 1.55)
                                .offset(x: column / 2)
                        }
                        if windowed {
                            Path { path in
                                path.move(to: CGPoint(x: column * (present + 0.5), y: 0.75))
                                path.addLine(to: CGPoint(x: column * (count - 0.5), y: 0.75))
                            }
                            .stroke(Self.stem, style: StrokeStyle(lineWidth: 1.55, dash: [3.2, 3]))
                        }
                    }
                }
                .frame(height: 1.55)
                .padding(.top, 7 + Self.disc / 2 - 0.8)
            }
        }
        .padding(.bottom, 10)
    }

    private func milestone(_ step: Step) -> some View {
        Button { toggle(lighting: step.id) } label: {
            VStack(spacing: 3) {
                jewel(step, inStory: false)
                    .padding(.bottom, 5)
                Text(verbatim: step.short ?? step.title)
                    .font(.system(size: 12.5, weight: step.state == .current ? .semibold : .medium))
                    .tracking(-0.15)
                    .foregroundStyle(.primary)
                if let shortDate = step.shortDate {
                    Text(verbatim: shortDate)
                        .font(.system(size: 11.5))
                        .tracking(-0.05)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.top, 7)
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [step.title, step.spokenDate].compactMap(\.self).joined(separator: ", ")))
        .accessibilityHint(Text("Afficher les détails"))
        .accessibilityHidden(isExpanded)
    }

    // MARK: - Unfolded

    /// Keep the compact strip about the wine. In the full story, each day of
    /// uploads follows that day's events and precedes today and the window.
    private var storySteps: [Step] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: attachments) { calendar.startOfDay(for: $0.createdAt) }
        var result = steps
        for day in groups.keys.sorted() {
            guard let files = groups[day] else { continue }
            let row = Step(
                id: "attachments-\(day.timeIntervalSince1970)",
                symbol: "paperclip",
                title: files.count == 1 ? String(localized: "Pièce jointe ajoutée") : String(localized: "Pièces jointes ajoutées"),
                occurredAt: day,
                attachments: files,
                date: day.compactDay
            )
            let index = result.firstIndex { step in
                step.isWindow || step.id == "today" || step.occurredAt.map {
                    calendar.compare($0, to: day, toGranularity: .day) == .orderedDescending
                } == true
            }
            result.insert(row, at: index ?? result.endIndex)
        }
        return result
    }

    private var unfolded: some View {
        let steps = storySteps
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                row(step, index: index, steps: steps)
            }
        }
        .padding(.top, 7)
        .padding(.bottom, 4)
    }

    private func row(_ step: Step, index: Int, steps: [Step]) -> some View {
        let next = index + 1 < steps.count ? steps[index + 1] : nil
        if step.isWindow {
            // The window's one line, centred on its disc.
            return AnyView(HStack(alignment: .center, spacing: 15) {
                storyJewel(step)
                story(step)
            })
        }
        return AnyView(HStack(alignment: .top, spacing: 15) {
            VStack(spacing: 0) {
                storyJewel(step)
                if let next {
                    connector(from: index, toWindow: next.isWindow, steps: steps)
                }
            }
            .frame(width: Self.disc)

            story(step)
                .padding(.bottom, next == nil ? 0 : 14)
        }
        .frame(minHeight: next == nil ? nil : 58, alignment: .top)
        .fixedSize(horizontal: false, vertical: true))
    }

    private func titleLabel(_ step: Step) -> some View {
        Text(verbatim: step.title)
            .font(.system(size: 15, weight: .semibold))
            .tracking(-0.28)
            .foregroundStyle(titleStyle(step))
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func dateLabel(_ step: Step) -> some View {
        if let date = step.date {
            Text(verbatim: date)
                .font(.system(size: 12))
                .tracking(-0.15)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize()
                .accessibilityLabel(Text(verbatim: step.spokenDate ?? date))
        }
    }

    private func tastingTitle(_ step: Step) -> some View {
        titleLabel(step)
            .fixedSize()
    }

    private func story(_ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if step.id == "tasted" {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        tastingTitle(step)
                        Spacer(minLength: 0)
                        dateLabel(step)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        tastingTitle(step)
                        dateLabel(step)
                    }
                }
                if !companions.isEmpty {
                    Button(action: onEditCompany) {
                        Text("Avec \(companions.firstNames)")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Avec \(companions.firstNames)"))
                    .accessibilityIdentifier("wine-history-company")
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    titleLabel(step)
                    Spacer(minLength: 0)
                    dateLabel(step)
                }
            }
            if !step.attachments.isEmpty {
                // Keep measurement stable without downloading files behind the strip.
                Group {
                    if showsStory {
                        AttachmentShelf(
                            attachments: step.attachments,
                            canEdit: canAttach,
                            onOpen: onOpen,
                            onDelete: onDelete
                        )
                    } else {
                        Color.clear
                    }
                }
                .frame(height: AttachmentShelf.tile.height)
                .id(step.attachments.last?.id ?? step.id)
                .padding(.top, 7)
            }
            if let slot = step.slot {
                slotRow(slot, detail: step.detail)
                    .padding(.top, 4)
            } else if let detail = step.detail {
                detailLabel(detail)
            }
        }
        .padding(.top, step.isWindow ? 0 : 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.wineWash)
                .padding(.horizontal, -9)
                .padding(.vertical, -5)
                .opacity(lit == step.id ? 1 : 0)
        }
        .modifier(StoryAccessibility(
            isContainer: !step.attachments.isEmpty || step.id == "tasted",
            label: accessibilitySummary(step)
        ))
        .accessibilityHidden(!showsStory)
    }

    private func accessibilitySummary(_ step: Step) -> String {
        var parts = [step.title]
        if let date = step.spokenDate { parts.append(date) }
        if let slot = step.slot {
            switch slot {
            case let .single(stop):
                if let cellar = stop.namedCellar { parts.append(cellar.name) }
                parts.append(stop.place.spoken)
            case let .move(from, to):
                parts.append(String(localized: "De \(from.text) vers \(to.arriving(from: from).text)"))
            }
        }
        if let detail = step.detail { parts.append(detail) }
        return parts.joined(separator: ", ")
    }

    private func detailLabel(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: 13))
            .tracking(-0.1)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The cellar when it must be told, then the slot. Only a cellar's name gives way.
    private func stopBadges(_ stop: Step.Stop) -> some View {
        HStack(spacing: 5) {
            if let cellar = stop.namedCellar {
                CellarTag(name: cellar.name, cellarID: cellar.id)
            }
            switch stop.place {
            case .slot:
                HomeWinePosition(position: stop.place)
                    .fixedSize()
                    .layoutPriority(1)
            case let .cellar(name):
                CellarTag(name: name, cellarID: stop.cellar?.id)
            }
        }
        .foregroundStyle(Color(light: 0x8B2442, dark: 0xD2D0D5))
    }

    private var moveArrow: some View {
        Image(systemName: "arrow.right")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
    }

    @ViewBuilder private func slotBadges(_ slot: Step.Slot) -> some View {
        switch slot {
        case let .single(stop):
            stopBadges(stop)
        case let .move(from, to):
            let end = to.arriving(from: from)
            // Two long names stand one under the other.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    stopBadges(from)
                    moveArrow
                    stopBadges(end)
                }
                VStack(alignment: .leading, spacing: 5) {
                    stopBadges(from)
                    HStack(spacing: 6) {
                        moveArrow
                        stopBadges(end)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("De \(from.text) vers \(end.text)"))
        }
    }

    @ViewBuilder private func slotRow(_ slot: Step.Slot, detail: String?) -> some View {
        if let detail {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    slotBadges(slot)
                    Text(verbatim: "·")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    detailLabel(detail)
                        .fixedSize()
                }
                VStack(alignment: .leading, spacing: 3) {
                    slotBadges(slot)
                    detailLabel(detail)
                }
            }
        } else {
            slotBadges(slot)
        }
    }

    private func titleStyle(_ step: Step) -> AnyShapeStyle {
        AnyShapeStyle(.primary)
    }

    /// The thread from one disc down to the next: pink, deepening along the story, or
    /// dotted in the ring's colour towards the drinking window.
    @ViewBuilder private func connector(from index: Int, toWindow: Bool, steps: [Step]) -> some View {
        if toWindow {
            Line()
                .stroke(Self.stem, style: StrokeStyle(lineWidth: 1.5, dash: [3.2, 3]))
                .frame(width: 2)
                .frame(maxHeight: .infinity)
                .padding(.vertical, 4)
        } else {
            let span = CGFloat(max(steps.filter { !$0.isWindow }.count - 1, 1))
            let top = thread.0.mix(with: thread.1, by: Double(CGFloat(index) / span))
            let bottom = thread.0.mix(with: thread.1, by: Double(CGFloat(index + 1) / span))
            LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
                .frame(width: 1.6)
                .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Discs

    private var isDark: Bool { colorScheme == .dark }
    private var thread: (Color, Color) {
        isDark ? (Color(hex: 0x411422), Color(hex: 0x8B2442)) : (Color(hex: 0xEDCBD6), Color(hex: 0xBF5A7C))
    }
    /// The arc round the window's glass: how much of the window has gone.
    private static let accent = Color(light: 0x8B2442, dark: 0xD95674)
    /// The ring round the present's disc.
    private static let stem = Color(light: 0xDDB8C3, dark: 0x631E35)
    private static let discGround = Color(light: 0xF9EDF1, dark: 0x2A1019)
    private static let nodeInk = Color(light: 0x8F2B4C, dark: 0xD98197)
    private static let attachmentInk = Color(light: 0x673C92, dark: 0xD1ADFF)
    private static let attachmentGround = Color(light: 0xF1E9FF, dark: 0x2E2140)

    /// The present of a bottle that was drunk: its glass clinks.
    private func isToasting(_ step: Step) -> Bool {
        step.id == "tasted" && step.state == .current
    }

    /// A disc of the story: a tap selects it and plays its symbol again.
    private func storyJewel(_ step: Step) -> some View {
        Button { replays[step.id, default: 0] &+= 1 } label: { jewel(step, inStory: true) }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
    }

    /// `inStory` says which layout draws it: the unfolded story or the strip.
    @ViewBuilder private func jewel(_ step: Step, inStory: Bool) -> some View {
        // A custom symbol of the catalogue (wine.cellar) is not a system symbol.
        let icon = MilestoneSymbol(
            image: UIImage(systemName: step.symbol) == nil ? Image(step.symbol) : Image(systemName: step.symbol),
            symbol: step.symbol,
            playsOnAppear: step.state == .current && inStory == showsStory,
            replay: inStory ? replays[step.id, default: 0] : 0
        )
            .font(.system(size: 15, weight: step.state == .current ? .semibold : .medium))
            .accessibilityHidden(true)
        let ground = Color(.systemBackground)
        Group {
            switch step.state {
            case .past where !step.attachments.isEmpty:
                icon
                    .foregroundStyle(Self.attachmentInk)
                    .frame(width: Self.disc, height: Self.disc)
                    .background(Self.attachmentGround, in: .circle)
            case .past:
                icon
                    .foregroundStyle(Self.nodeInk)
                    .frame(width: Self.disc, height: Self.disc)
                    .background {
                        Circle().fill(LinearGradient(
                            colors: isDark ? [Self.discGround] : [Self.discGround.mix(with: .wine, by: 0.16), Self.discGround],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                    }
                    .overlay { Circle().strokeBorder(Color.wine.opacity(isDark ? 0 : 0.13), lineWidth: 0.7) }
                    .background(Circle().fill(ground).padding(-3))
            case .current:
                Group {
                    if isToasting(step) {
                        ToastingGlass(isActive: inStory == showsStory, replay: inStory ? replays[step.id, default: 0] : 0)
                    } else {
                        icon
                    }
                }
                    .foregroundStyle(.white)
                    .frame(width: Self.disc, height: Self.disc)
                    .background {
                        Circle().fill(LinearGradient(
                            colors: isDark ? [Color.wine] : [Color(hex: 0xBC4768), Color(hex: 0x801438)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                    }
                    .background(Circle().fill(ground).padding(-2.5))
                    .background(Circle().fill(Self.stem).padding(-4))
                    .shadow(color: Color(hex: 0xB51A47).opacity(isDark ? 0 : 0.15), radius: 7, y: 3)
            case let .window(progress):
                icon
                    .foregroundStyle(Self.nodeInk)
                    .frame(width: Self.disc, height: Self.disc)
                    .background(Circle().fill(ground))
                    .overlay { Circle().strokeBorder(Self.stem, lineWidth: 1.4) }
                    .overlay {
                        if let progress, progress > 0 {
                            Circle()
                                .inset(by: 0.6)
                                .trim(from: 0, to: min(progress, 1))
                                .stroke(Self.accent, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                    }
                    .background(Circle().fill(ground).padding(-3))
            }
        }
    }

    /// A vertical line down the middle of its frame.
    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            }
        }
    }

    /// Plain history rows announce as one static text so VoiceOver reads the title,
    /// date, position badge(s), and detail together; rows with interactive controls
    /// keep their children reachable.
    private struct StoryAccessibility: ViewModifier {
        let isContainer: Bool
        let label: String

        func body(content: Content) -> some View {
            if isContainer {
                content.accessibilityElement(children: .contain)
            } else {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: label))
                    .accessibilityAddTraits(.isStaticText)
            }
        }
    }
}

extension WineTimeline.Step {
    static let previewInCellar: [WineTimeline.Step] = [
        .init(id: "acquired", symbol: "gift", title: "Offerte par Julien", short: "Reçue", date: "12 sept 2026", shortDate: "12 sept", detail: "Valeur 250 €"),
        .init(id: "in-0", symbol: "tray.and.arrow.down", title: "Entrée en cave", short: "Entrée", date: "4 oct 2026", shortDate: "4 oct", slot: .single("B3")),
        .init(id: "move-1", symbol: "arrow.left.arrow.right", title: "Déplacée par Marie", short: "Déplacée", date: "2 nov 2026", shortDate: "2 nov", slot: .move(from: "B3", to: "A1")),
        .init(id: "today", symbol: "wine.cellar", title: "Aujourd’hui", date: "15 déc 2026", shortDate: "15 déc", detail: "En cave depuis 2 mois", state: .current),
        .init(id: "window", symbol: "wineglass", title: "Dégustation", date: "Encore 8 ans de garde", shortDate: "2021 – 2034", state: .window(progress: 5.0 / 13)),
    ]

    static let previewTasted: [WineTimeline.Step] = [
        .init(id: "acquired", symbol: "bag", title: "Achetée", short: "Achat", date: "12 sept 2026", shortDate: "12 sept", detail: "Prix d'achat · 250 €"),
        .init(id: "in-0", symbol: "tray.and.arrow.down", title: "Entrée en cave", short: "Entrée", date: "4 oct 2026", shortDate: "4 oct", slot: .single("A1")),
        .init(id: "out-1", symbol: "tray.and.arrow.up", title: "Sortie de la cave", short: "Sortie", date: "8 nov 2026", shortDate: "8 nov", slot: .single("A1")),
        .init(id: "tasted", symbol: "wineglass", title: "Dégustée", date: "8 nov 2026", shortDate: "8 nov", state: .current),
        .init(id: "window", symbol: "wineglass", title: "Garde", date: "2025 – 2040", shortDate: "2025 – 2040", state: .window(progress: nil)),
    ]
}

#Preview("In cellar") {
    ScrollView {
        WineTimeline(steps: WineTimeline.Step.previewInCellar)
            .padding(24)
    }
}

#Preview("Tasted") {
    WineTimeline(steps: WineTimeline.Step.previewTasted, companions: [.init(name: "Jean"), .init(name: "Marie")])
        .padding(24)
}

#Preview("Short histories") {
    VStack(spacing: 24) {
        WineTimeline(steps: Array(WineTimeline.Step.previewTasted.prefix(1)))
        WineTimeline(steps: Array(WineTimeline.Step.previewInCellar[1...1]) + [WineTimeline.Step.previewInCellar[3]])
        WineTimeline(steps: Array(WineTimeline.Step.previewTasted.suffix(2)))
    }
    .padding(24)
}

#Preview("Largest text") {
    WineTimeline(steps: WineTimeline.Step.previewInCellar)
        .padding(24)
        .environment(\.dynamicTypeSize, .accessibility3)
}
