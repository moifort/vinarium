import SwiftUI

/// The latest placements and removals share a timeline. Direction stays in the
/// accessibility label even though only the arrow is visible.
struct HomeCellarActivity: View {
    let items: [HomeWineList.Item]
    let onSeeAll: () -> Void
    let onOpen: (String) -> Void

    private let ground = Color(light: 0xF6F5F6, dark: 0x1C1C1E)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HomeSectionHeader(title: "Activité récente de la cave", onTapped: onSeeAll)
            VStack(spacing: 0) {
                ForEach(items) { item in
                    Button { onOpen(item.wineId) } label: {
                        row(item)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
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

    private func row(_ item: HomeWineList.Item) -> some View {
        CellarActivityRow(
            item: item, ground: ground, first: item.id == items.first?.id, last: item.id == items.last?.id
        ) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    if let position = item.position, !position.isEmpty {
                        HomeWinePosition(position: position, compact: true)
                        Text(verbatim: "·").accessibilityHidden(true)
                    }
                    if let date = item.dateLabel { Text(verbatim: date) }
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 3) {
                    if let position = item.position, !position.isEmpty {
                        Text(verbatim: position.text)
                            .accessibilityLabel(Text(verbatim: position.spoken))
                    }
                    if let date = item.dateLabel { Text(verbatim: date) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }
}

/// The same direction, timeline and bottle artwork on Home and in the full journal.
struct CellarActivityRow<Caption: View>: View {
    let item: HomeWineList.Item
    let ground: Color
    let first: Bool
    let last: Bool
    var singleLine = false
    var exitCount = 1
    @ViewBuilder let caption: () -> Caption
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            marker.frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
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
                caption()
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 14)
        .padding(.trailing, typeSize.isAccessibilitySize ? 14 : 94)
        .frame(minHeight: 79)
        .background(alignment: .leading) {
            GeometryReader { proxy in
                let half = proxy.size.height / 2
                Rectangle()
                    .fill(.quaternary)
                    .frame(width: 1.5)
                    .padding(.top, first ? half : 0)
                    .padding(.bottom, last ? half : 0)
                    .padding(.leading, 24)
            }
        }
        .background(alignment: .trailing) {
            if !typeSize.isAccessibilitySize {
                portrait(item).frame(width: 130)
            }
        }
        .contentShape(.rect)
    }

    /// Your own move is a plain arrow. A housemate's shows their initial, with the
    /// arrow in its corner; only VoiceOver reads the full name.
    @ViewBuilder private var marker: some View {
        let direction = item.hasLeftCellar ? String(localized: "Sortie") : String(localized: "Entrée")
        if let name = item.memberName, let initial = MemberInitial.letter(of: name) {
            MemberInitial(name: name, letter: initial)
                .padding(4)
                .background(ground, in: Circle())
                .overlay(alignment: .bottomTrailing) {
                    arrow(size: 12)
                        .padding(1.5)
                        .background(ground, in: Circle())
                        .offset(x: 1.5, y: 1.5)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(direction), \(name)"))
        } else {
            arrow(size: 21)
                .accessibilityLabel(Text(verbatim: direction))
                .padding(.vertical, 4)
                .background(ground)
        }
    }

    private func arrow(size: CGFloat) -> some View {
        Image(systemName: item.hasLeftCellar ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
            .font(.system(size: size))
            .foregroundStyle(
                item.hasLeftCellar ? Color(light: 0xC83C48, dark: 0xEE6470) : Color(light: 0x218454, dark: 0x37B87B)
            )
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
