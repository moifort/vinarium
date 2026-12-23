import SwiftUI
import UIKit

extension Image {
    /// A symbol by its name, whether the system ships it or the app draws it.
    init(symbol name: String) {
        self = UIImage(systemName: name) == nil ? Image(name) : Image(systemName: name)
    }
}

#Preview {
    HStack(spacing: 16) {
        Image(symbol: "cabinet")
        Image(symbol: "bottle.pile")
    }
    .font(.title)
}
