import Foundation

/// The sizes of a move's rows, worked out from the width and the cellar's columns: every
/// slot of a small cellar fits, a reserve scrolls sideways.
struct MoveLayout: Equatable {
    let cell: CGSize
    /// The slots of a row do not all fit.
    let isWide: Bool

    static let gap: CGFloat = 5
    static let margin: CGFloat = 14
    /// Above the first row, for its tab.
    static let top: CGFloat = 13
    /// Around the slots, for the ring of the bottle being moved.
    static let ringSpace: CGFloat = 4
    /// The title over the bottles standing without a slot.
    static let title: CGFloat = 26
    /// Bottles without a slot are drawn at one size, whatever the cellar.
    static let shelf = MoveLayout(cell: CGSize(width: 56, height: 72), isWide: true)

    /// Narrower than this, a slot shows too little of its label: the row scrolls instead.
    private static let narrowest: CGFloat = 41

    private init(cell: CGSize, isWide: Bool) {
        self.cell = cell
        self.isWide = isWide
    }

    init(width: CGFloat, cols: Int) {
        let columns = CGFloat(max(cols, 1))
        let fitting = ((width - 2 * Self.margin - (columns - 1) * Self.gap) / columns).rounded(.down)
        isWide = fitting < Self.narrowest
        let side = isWide ? 50 : min(66, fitting)
        cell = CGSize(width: side, height: min(84, max(60, (side * 1.28).rounded())))
    }

    /// From one row to the next.
    var pitch: CGFloat { cell.height + 19 }
    /// A title and the bottles under it.
    var shelfHeight: CGFloat { Self.title + pitch }

    func height(rows: Int) -> CGFloat { CGFloat(rows) * pitch }

    func x(_ index: Int) -> CGFloat { Self.margin + CGFloat(index) * (cell.width + Self.gap) }

    /// How far a row scrolls to show a slot in its middle.
    func offset(centering index: Int, of count: Int, in width: CGFloat) -> CGFloat {
        let content = x(count) - Self.gap + Self.margin
        return min(max(0, x(index) + cell.width / 2 - width / 2), max(0, content - width))
    }
}
