import SwiftUI

/// The colours the home and the wine page share, after the wine's colour: the tile a
/// bottle stands on in a row and the dot that says the colour; the landscape's vines
/// take it too. One place, so a wine wears the same colours on every screen.
enum WineTint: Equatable {
    case red, white, rosé, sparkling, other

    init(beverageType: BeverageType, subtype: BeverageSubtype? = nil, color: WineColor?) {
        guard beverageType == .wine else { self = .other; return }
        if subtype == .sparkling { self = .sparkling; return }
        self = switch color {
        case .white: .white
        case .rosé: .rosé
        case .red, nil: .red
        }
    }

    /// The card a bottle stands on: a pale tint of the wine's colour, a shade dimmer
    /// in the dark but still light, so the bottle keeps its light. Cool and clear,
    /// never yellowed.
    var tile: Color {
        switch self {
        case .red: Color(light: 0xF8E3EA, dark: 0xDDC3CD)
        case .white: Color(light: 0xE9F2EC, dark: 0xCAD8CF)
        case .rosé: Color(light: 0xFCE5EB, dark: 0xE2C6CF)
        case .sparkling: Color(light: 0xE4EFF4, dark: 0xC6D6DF)
        case .other: Color(light: 0xF4E8E4, dark: 0xD8C9C4)
        }
    }

    /// What is written on a tile: dark in both appearances, as the tile is pale.
    static let tileInk = Color(hex: 0x43192A)

    /// The small dot that says the colour beside the region.
    var swatch: Color {
        switch self {
        case .red: Color(hex: 0x8B1E36)
        case .white: Color(hex: 0xC09938)
        case .rosé: Color(hex: 0xE59887)
        case .sparkling: Color(hex: 0xCDA547)
        case .other: Color(hex: 0xB0782E)
        }
    }
}

extension Color {
    /// The wine red of the shapes: the stars, the slot's dot, the carousel's dot, the
    /// drinking window's bar and marker, the present on the history. The same deep red in
    /// both appearances.
    static let wine = Color(hex: 0x8B2442)
    /// The wine red of the words: the links and the small accents (the slot, "Prêt à
    /// boire", "Voir plus", "Modifier"). Deep in the light, lifted on black so it reads.
    static let wineInk = Color(light: 0x8B2442, dark: 0xD95674)
    /// A wash of it, for a track or a selected ground.
    static let wineWash = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 139 / 255, green: 36 / 255, blue: 66 / 255, alpha: 0.24)
            : UIColor(red: 145 / 255, green: 35 / 255, blue: 68 / 255, alpha: 0.07)
    })
    /// The bottles lit on a cellar's small plan: the shape red in the light. On black, where the
    /// red sank into the grey slots, the light grey of the position tag beside it.
    static let winePlanLit = Color(light: 0x8B2442, dark: 0xD2D0D5)
    /// The empty slots of a cellar's small plan: faint in the light, clearer on black,
    /// where a faint grey sinks into the card.
    static let planSlot = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1, alpha: 0.3)
            : UIColor(white: 0, alpha: 0.14)
    })
    /// The main button's fill, and the ink on it: the same in both appearances.
    static let wineButton = Color(hex: 0x84223E)
    static let wineButtonInk = Color.white
}
