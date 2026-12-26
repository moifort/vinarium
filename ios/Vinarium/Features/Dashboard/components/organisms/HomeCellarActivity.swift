import SwiftUI

/// The latest placements and removals share a timeline, grouped by period: a period is
/// written once, above its first move. Direction and the exact day stay in the
/// accessibility text even though only the arrow and the period are visible.
struct HomeCellarActivity: View {
    let items: [HomeWineList.Item]
    let onSeeAll: () -> Void
    let onOpen: (String) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    private let ground = Color(light: 0xF6F5F6, dark: 0x1C1C1E)

    var body: some View {
        let openings = Self.openings(items)
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: "Activité récente de la cave", onTapped: onSeeAll)
            VStack(spacing: 0) {
                ForEach(items) { item in
                    Button { onOpen(item.wineId) } label: {
                        row(item, period: openings[item.id])
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(Text(verbatim: item.spokenDate ?? ""))
                    .accessibilityIdentifier(item.hasLeftCellar ? "recent-move-exit" : "recent-move-entry")
                    .overlay(alignment: .top) {
                        if item.id != items.first?.id { Divider().padding(.leading, 48) }
                    }
                }
            }
            .background(ground)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, 20)
        }
    }

    /// The period each row opens, by row: only the first move of a period has one.
    static func openings(
        _ items: [HomeWineList.Item], now: Date = .now, calendar: Calendar = .autoupdatingCurrent
    ) -> [String: MovementPeriod] {
        var openings: [String: MovementPeriod] = [:]
        var current: MovementPeriod?
        for item in items {
            guard let date = item.date else { continue }
            let period = MovementPeriod(of: date, now: now, calendar: calendar)
            if period != current { openings[item.id] = period }
            current = period
        }
        return openings
    }

    private func row(_ item: HomeWineList.Item, period: MovementPeriod?) -> some View {
        CellarActivityRow(
            item: item, ground: ground, first: item.id == items.first?.id, last: item.id == items.last?.id,
            style: .compact(period: period?.title)
        ) {
            caption(item)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// One line while everything fits; else the member takes a line of their own.
    @ViewBuilder private func caption(_ item: HomeWineList.Item) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 3) {
                member(item)
                cellar(item)
                if let position = item.position, !position.isEmpty {
                    Text(verbatim: position.text)
                        .accessibilityLabel(Text(verbatim: position.spoken))
                }
            }
        } else if item.memberName == nil {
            place(item)
        } else {
            let place = place(item)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Self.spacing(item)) {
                    member(item)
                    place
                }
                // It fits, yet a stack offers each half the width: the slot would be cut.
                .fixedSize()
                VStack(alignment: .leading, spacing: 4) {
                    member(item)
                    place
                }
            }
        }
    }

    /// Only the names give way: the slot stays whole.
    private func place(_ item: HomeWineList.Item) -> some View {
        HStack(spacing: Self.spacing(item)) {
            cellar(item)
            if let position = item.position, !position.isEmpty {
                switch position {
                case .slot:
                    HomeWinePosition(position: position, compact: true)
                        .layoutPriority(1)
                case let .cellar(name):
                    CellarTag(name: name, cellarID: item.cellar?.id)
                }
            }
        }
    }

    @ViewBuilder private func member(_ item: HomeWineList.Item) -> some View {
        if let member = item.memberName { MemberTag(name: member) }
    }

    /// A name a little too long shrinks before it is cut.
    @ViewBuilder private func cellar(_ item: HomeWineList.Item) -> some View {
        if let cellar = Self.namedCellar(item) {
            CellarTag(name: cellar.name, cellarID: cellar.id)
                .minimumScaleFactor(0.85)
        }
    }

    /// A cellar without slots already reads as its name.
    private static func namedCellar(_ item: HomeWineList.Item) -> MovementCellar? {
        if case .slot = item.position { item.cellar } else { nil }
    }

    private static func spacing(_ item: HomeWineList.Item) -> CGFloat {
        namedCellar(item) == nil ? 6 : 5
    }
}

private extension VerticalAlignment {
    /// The height of the arrow on a movement's row: the name's line when the row sets it,
    /// the middle of the row otherwise.
    private enum MovementArrow: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    static let movementArrow = VerticalAlignment(MovementArrow.self)
}

/// The same direction, timeline and bottle artwork on Home and in the full journal.
struct CellarActivityRow<Caption: View>: View {
    enum Style: Equatable {
        /// The journal: every row as high, the arrow in its middle.
        case regular
        /// Home: as low as its text, the arrow on the name's line, below the period the
        /// row opens. The bottle runs behind both.
        case compact(period: String?)
    }

    let item: HomeWineList.Item
    let ground: Color
    let first: Bool
    let last: Bool
    var style: Style = .regular
    var singleLine = false
    var exitCount = 1
    @ViewBuilder let caption: () -> Caption
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .movementArrow, spacing: 12) {
            marker.frame(width: 22)
            text
        }
        .padding(.leading, 14)
        .padding(.trailing, typeSize.isAccessibilitySize ? 14 : 94)
        .frame(minHeight: style == .regular ? 79 : nil)
        // From one arrow to the next: middle rows span top to bottom; the first and last
        // start or end at their own arrow, and what runs past the row is clipped.
        .background(alignment: .leading) {
            if !first && !last { thread }
        }
        .background(alignment: Alignment(horizontal: .leading, vertical: .movementArrow)) {
            if first != last {
                if first {
                    thread.alignmentGuide(.movementArrow) { $0[.top] }
                } else {
                    thread.alignmentGuide(.movementArrow) { $0[.bottom] }
                }
            }
        }
        .background(alignment: .trailing) {
            if !typeSize.isAccessibilitySize {
                portrait(item).frame(width: 130)
            }
        }
        .clipped()
        .contentShape(.rect)
    }

    @ViewBuilder private var text: some View {
        switch style {
        case .regular:
            VStack(alignment: .leading, spacing: 4) {
                name
                caption()
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        case let .compact(period):
            VStack(alignment: .leading, spacing: 3) {
                if let period {
                    Text(verbatim: period)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        // The row says its exact day.
                        .accessibilityHidden(true)
                }
                name.alignmentGuide(.movementArrow) { $0[VerticalAlignment.center] }
                caption()
            }
            .padding(.top, 9)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var name: some View {
        let title = Text(verbatim: item.name + (item.vintage.map { " \($0)" } ?? ""))
            .font(.callout.weight(.semibold))
            .tracking(-0.4)
            .lineLimit(!singleLine && typeSize.isAccessibilitySize ? nil : 1)
        if item.hasLeftCellar && exitCount > 1 {
            HStack(alignment: .center, spacing: 6) {
                title.truncationMode(.tail)
                CellarCountTag(count: exitCount)
                    .accessibilityLabel(Text("\(exitCount) bouteilles sorties"))
                    .fixedSize()
            }
        } else {
            title
        }
    }

    private var thread: some View {
        Rectangle()
            .fill(.quaternary)
            .frame(width: 1.5)
            .padding(.leading, 24)
    }

    private var marker: some View {
        Image(systemName: item.hasLeftCellar ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
            .font(.system(size: 16))
            .foregroundStyle(
                item.hasLeftCellar ? Color(light: 0xC83C48, dark: 0xEE6470) : Color(light: 0x218454, dark: 0x37B87B)
            )
            .accessibilityLabel(item.hasLeftCellar ? Text("Sortie") : Text("Entrée"))
            .padding(.vertical, 4)
            .background(ground)
    }

    private func portrait(_ item: HomeWineList.Item) -> some View {
        GeometryReader { proxy in
            let style = item.style
            let label = style.labelCenter
            // At the same height a flask can be twice as wide as a wine bottle and run under
            // the text: past 100 drawing units it is scaled down. Wines keep their size.
            let fit = item.beverageType == .wine ? 1 : min(1, 100 / style.outline.width)
            let height = 198 * fit
            let scale = height / 300
            ZStack {
                HomeWineBackdrop(tint: item.tint, square: true)
                    .overlay {
                        LinearGradient(colors: [ground, .clear], startPoint: .leading, endPoint: .trailing)
                    }
                BottleArtwork(
                    style: style, producer: item.producer, name: item.name, vintage: item.vintage,
                    height: height, legible: true
                )
                .rotationEffect(.degrees(28), anchor: UnitPoint(x: label.x / style.canvasWidth, y: label.y / 300))
                .position(
                    x: proxy.size.width - (fit < 1 ? 42 : 48) + (style.canvasWidth / 2 - label.x) * scale,
                    y: proxy.size.height / 2 + height / 2 - label.y * scale
                )
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

#Preview {
    HomeCellarActivity(items: DashboardPage.Content.sample.recent, onSeeAll: {}, onOpen: { _ in })
}

#if DEBUG
#Preview("Trois périodes") {
    HomeCellarActivity(items: DashboardPage.Content.withCupboard.recent, onSeeAll: {}, onOpen: { _ in })
}
#endif
