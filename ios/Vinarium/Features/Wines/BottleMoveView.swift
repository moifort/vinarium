import SwiftUI

struct BottleMoveView: View {
    let wineId: String
    let wineName: String
    var wineBeverageType: BeverageType = .wine
    let wineColor: WineColor?
    let wineVintage: Int?
    let currentRow: String
    let currentCol: Int
    /// The cellar the bottle stands in.
    var currentCellarId: String? = nil
    var onCancel: () -> Void = {}
    /// Called with the slot the bottle now occupies: row label, column label.
    let onMoved: (String, Int) -> Void

    @State private var bottles: [CellarBottle] = []
    @State private var rows = 6
    @State private var cols = 8
    @State private var isLoading = true
    @State private var error: String?
    @State private var isMoving = false
    @State private var cellars: [CellarSummary] = []
    /// The cellar whose grid is shown, nil for the primary one. Opens directly on
    /// the bottle's own cellar so secondary cellars load in one round trip instead of two.
    @State private var cellarId: String?

    init(
        wineId: String,
        wineName: String,
        wineBeverageType: BeverageType = .wine,
        wineColor: WineColor?,
        wineVintage: Int?,
        currentRow: String,
        currentCol: Int,
        currentCellarId: String? = nil,
        onCancel: @escaping () -> Void = {},
        onMoved: @escaping (String, Int) -> Void
    ) {
        self.wineId = wineId
        self.wineName = wineName
        self.wineBeverageType = wineBeverageType
        self.wineColor = wineColor
        self.wineVintage = wineVintage
        self.currentRow = currentRow
        self.currentCol = currentCol
        self.currentCellarId = currentCellarId
        self.onCancel = onCancel
        self.onMoved = onMoved
        _cellarId = State(initialValue: currentCellarId)
    }

    private var currentPosition: String { "\(currentRow)\(currentCol)" }

    /// The bottle's own slot is only "here" in its own cellar.
    private var showsOwnCellar: Bool {
        let shown = cellarId ?? cellars.first(where: \.isPrimary)?.id
        return currentCellarId == nil || shown == currentCellarId
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    LoadingStateView(label: "Chargement de la cave...")
                } else if error != nil {
                    // Nothing shows, and a pull tries again.
                    PullToRefreshSpace()
                        .refreshable { await loadData() }
                } else {
                    BottleMovePage(
                        wineName: wineName,
                        wineBeverageType: wineBeverageType,
                        wineColor: wineColor,
                        wineVintage: wineVintage,
                        currentPosition: CellarPositionLabel.text(
                            currentPosition,
                            cellarId: currentCellarId,
                            cellars: cellars.map { ($0.id, $0.name) }
                        ),
                        groups: mappedGroups,
                        isMoving: isMoving,
                        cellars: cellars,
                        selectedCellarId: $cellarId,
                        onCancel: onCancel,
                        onMoveConfirmed: { row, col in moveBottle(row: row, col: col) }
                    )
                }
            }
            .task(id: cellarId) {
                await loadData()
            }
        }
    }

    private var mappedGroups: [BottleMovePage.Group] {
        let occupantByPosition = Dictionary(uniqueKeysWithValues: bottles.map { ($0.position, $0) })
        return (0..<rows).map { rowIdx in
            let rowLetter = String(UnicodeScalar(65 + rowIdx)!)
            let cells: [BottleMovePage.Cell] = (1...cols).map { col in
                let label = "\(rowLetter)\(col)"
                if showsOwnCellar, label == currentPosition {
                    return .init(row: rowLetter, col: col, label: label, state: .current)
                }
                if let occupant = occupantByPosition[label] {
                    return .init(
                        row: rowLetter, col: col, label: label,
                        state: .occupied(
                            name: occupant.wine.name,
                            beverageType: occupant.wine.beverageType,
                            color: occupant.wine.color
                        )
                    )
                }
                return .init(row: rowLetter, col: col, label: label, state: .empty)
            }
            return .init(row: rowLetter, cells: cells)
        }
    }

    private func loadData() async {
        do {
            // The grid is drawn at its configured size, not a fixed 6x8: a resized
            // cellar would otherwise hide the slots outside that default.
            let grid: CellarGrid
            do {
                grid = try await CellarAPI.grid(withSuggestion: false, cellarId: cellarId)
            } catch let error as APIError where error.domainCode == "NOT_FOUND" && cellarId != nil {
                cellarId = nil
                return
            }
            cellars = grid.cellars
            bottles = grid.bottles
            rows = grid.rows
            cols = grid.cols
            error = nil
            isLoading = false
        } catch {
            self.error = reportError(error)
            isLoading = false
        }
    }

    private func moveBottle(row: String, col: Int) {
        isMoving = true
        Task {
            do {
                try await CellarAPI.move(
                    wineId: wineId,
                    rowLabel: row,
                    colLabel: col,
                    cellarId: cellarId ?? cellars.first(where: \.isPrimary)?.id
                )
                onMoved(row, col)
            } catch {
                self.error = reportError(error)
            }
            isMoving = false
        }
    }
}

#Preview {
    BottleMoveView(
        wineId: "preview",
        wineName: "Château Margaux",
        wineColor: .red,
        wineVintage: 2018,
        currentRow: "A",
        currentCol: 1,
        onMoved: { _, _ in }
    )
}
