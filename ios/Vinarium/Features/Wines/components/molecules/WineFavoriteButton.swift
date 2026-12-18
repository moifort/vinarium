import SwiftUI

struct WineFavoriteButton: View {
    let isFavorite: Bool
    let action: () -> Void

    var body: some View {
        ToolbarIconButton(
            title: isFavorite ? "Retirer des favoris" : "Ajouter aux favoris",
            systemImage: isFavorite ? "heart.fill" : "heart",
            action: action
        )
        .tint(isFavorite ? Color(hex: 0xFF4058) : nil)
        .accessibilityIdentifier("toolbar-favorite-button")
    }
}

#Preview {
    @Previewable @State var favorite = true
    NavigationStack {
        Color.clear.toolbar {
            ToolbarItem {
                WineFavoriteButton(isFavorite: favorite) { favorite.toggle() }
            }
        }
    }
}
