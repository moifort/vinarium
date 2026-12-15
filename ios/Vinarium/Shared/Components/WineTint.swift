import SwiftUI

/// The colours the home and the wine page share, after the wine's colour: the tile a
/// bottle stands on in a row, the dot that says the colour, and the landscape behind
/// it. One place, so a wine wears the same colours on every screen.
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

    /// The light card a bottle stands on, dimmed to a near black in the dark.
    var tile: Color {
        let light: UInt32 = switch self {
        case .red: 0xF1E2DD
        case .white: 0xF3EBD8
        case .rosé: 0xF7E5DF
        case .sparkling: 0xE4E9DF
        case .other: 0xF0E6DA
        }
        return Color(light: light, dark: Self.dimmed(light))
    }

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

    /// The pink evening for the reds and rosés, the green morning for the whites.
    var landscape: VineyardLandscape.Palette {
        switch self {
        case .white, .sparkling: .morning
        case .red, .rosé, .other: .dusk
        }
    }

    /// 23 % of the tile over the dark page, as the board dims its tiles.
    private static func dimmed(_ hex: UInt32) -> UInt32 {
        let ground: UInt32 = 0x171315
        func channel(_ shift: UInt32) -> UInt32 {
            let a = Double((hex >> shift) & 0xFF), b = Double((ground >> shift) & 0xFF)
            return UInt32((a * 0.23 + b * 0.77).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }
}

extension Color {
    /// The wine red of the links, the dots and the slot: deep in the light, a soft
    /// pink in the dark.
    static let wine = Color(light: 0x8B2442, dark: 0xF3A5B7)
    /// A wash of it, for a track or a selected ground.
    static let wineWash = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 243 / 255, green: 165 / 255, blue: 183 / 255, alpha: 0.12)
            : UIColor(red: 145 / 255, green: 35 / 255, blue: 68 / 255, alpha: 0.07)
    })
    /// The main button's fill, and the ink on it.
    static let wineButton = Color(light: 0x84223E, dark: 0xF4ADBA)
    static let wineButtonInk = Color(light: 0xFFFFFF, dark: 0x35101F)
}
