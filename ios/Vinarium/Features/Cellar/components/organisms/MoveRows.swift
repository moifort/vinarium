import SwiftUI

/// How far each row of a reserve is scrolled, kept out of the page's state: a row being
/// scrolled redraws nothing, and a bottle taking off still leaves from where it stands.
@MainActor
final class MoveRowOffsets {
    /// By row and by what filters it: a row filtered otherwise starts over.
    var byRow: [String: CGFloat] = [:]
}

/// One row of the cellar, its tab perched on the left edge.
struct MoveRowShelf<Cell: View>: View {
    let row: MoveGrid.Row
    /// Names the row in `offsets`.
    let key: String
    let layout: MoveLayout
    let width: CGFloat
    /// The slot a reserve's row opens on, counted among those shown.
    var centered: Int?
    let offsets: MoveRowOffsets
    @ViewBuilder let cell: (GridSlot) -> Cell

    @State private var position = ScrollPosition(edge: .leading)
    @State private var didPosition = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if layout.isWide {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: MoveLayout.gap) { cells }
                        .padding(.horizontal, MoveLayout.margin)
                        .padding(.vertical, MoveLayout.ringSpace)
                }
                .scrollIndicators(.hidden)
                .scrollPosition($position)
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, offset in
                    if didPosition { offsets.byRow[key] = offset }
                }
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.width } action: { _, contentWidth in
                    guard !didPosition, contentWidth > width else { return }
                    didPosition = true
                    let opening = centered.map { layout.offset(centering: $0, of: row.slots.count, in: width) }
                    let target = offsets.byRow[key] ?? opening ?? 0
                    offsets.byRow[key] = target
                    if target > 0 { position.scrollTo(x: target) }
                }
                .frame(height: layout.cell.height + 2 * MoveLayout.ringSpace)
            } else {
                HStack(spacing: MoveLayout.gap) { cells }
                    .padding(.horizontal, MoveLayout.margin)
                    .padding(.vertical, MoveLayout.ringSpace)
            }
            CaveRowTab(label: row.label, onSheet: true)
                .offset(y: -7)
        }
        .frame(height: layout.pitch, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("move-row-\(row.label)")
    }

    private var cells: some View {
        ForEach(row.slots, id: \.self) { cell($0) }
    }
}

/// Bottles standing without a slot, under their kind or as cases.
struct MoveLooseShelf: View {
    let title: Text
    let identifier: String
    let wines: [MoveGrid.LooseWine]
    var ringedBottleId: String?
    /// Nil when they are only there to be seen.
    var onTake: ((MoveBottle) -> Void)?

    private let layout = MoveLayout.shelf

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
                .font(.headline)
                .frame(height: MoveLayout.title, alignment: .top)
                .padding(.horizontal, 20)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(identifier)
            ScrollView(.horizontal) {
                HStack(spacing: MoveLayout.gap) {
                    ForEach(wines) { wine in
                        let thumbnail = MoveThumbnail(
                            content: .bottle(wine.bottle.look, count: wine.count), size: layout.cell,
                            ring: wine.bottle.id == ringedBottleId ? .moved : nil
                        )
                        if let onTake {
                            Button { onTake(wine.bottle) } label: { thumbnail }
                                .buttonStyle(MovePressStyle())
                                .accessibilityLabel(Text(verbatim: spoken(wine)))
                                .accessibilityIdentifier("move-loose-\(wine.bottle.id)")
                        } else {
                            thumbnail
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(Text(verbatim: spoken(wine)))
                                .accessibilityIdentifier("move-loose-\(wine.bottle.id)")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, MoveLayout.ringSpace)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .frame(height: layout.shelfHeight, alignment: .top)
    }

    private func spoken(_ wine: MoveGrid.LooseWine) -> String {
        [
            wine.bottle.look.title, wine.bottle.look.subtitle,
            wine.count > 1 ? String(localized: "\(wine.count) bouteilles en cave") : nil,
        ].compactMap(\.self).joined(separator: ", ")
    }
}

/// A bottle on its way to its new slot, lifted above the others.
struct MovingThumbnail: View {
    let bottle: MoveBottle
    let size: CGSize
    let from: CGPoint
    let to: CGPoint
    let isLeading: Bool
    let onLanded: () -> Void

    @State private var progress: CGFloat = 0

    var body: some View {
        MoveThumbnail(content: .bottle(bottle.look), size: size)
            .shadow(color: .black.opacity(0.32), radius: 11, y: 10)
            .modifier(Arc(progress: progress, from: from, to: to, isLeading: isLeading))
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.timingCurve(0.4, 0.1, 0.2, 1, duration: MoveFlight.duration / .seconds(1))) {
                    progress = 1
                } completion: {
                    onLanded()
                }
            }
    }

    private struct Arc: ViewModifier, Animatable {
        var progress: CGFloat
        let from: CGPoint
        let to: CGPoint
        let isLeading: Bool

        nonisolated var animatableData: CGFloat {
            get { progress }
            set { progress = newValue }
        }

        func body(content: Content) -> some View {
            let lift = sin(progress * .pi)
            content
                .scaleEffect(1 + lift * (isLeading ? 0.14 : -0.08))
                .offset(
                    x: from.x + (to.x - from.x) * progress,
                    y: from.y + (to.y - from.y) * progress - lift * (isLeading ? 14 : -10)
                )
        }
    }
}

/// The rows shaking their head: the slot was taken.
struct MoveShake: GeometryEffect {
    var count: CGFloat

    var animatableData: CGFloat {
        get { count }
        set { count = newValue }
    }

    func effectValue(size _: CGSize) -> ProjectionTransform {
        let turn = count - count.rounded(.down)
        return ProjectionTransform(CGAffineTransform(translationX: -6 * sin(turn * 4 * .pi) * (1 - turn), y: 0))
    }
}

#Preview {
    MoveLooseShelf(
        title: Text(verbatim: "Whisky"), identifier: "whisky",
        wines: [.init(bottle: MoveBottle(id: "a", look: .cupboard[0]), count: 2)]
    )
}
