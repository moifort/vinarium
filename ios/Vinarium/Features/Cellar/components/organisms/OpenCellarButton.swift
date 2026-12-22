import SwiftUI

/// The one way into a cellar without slots: no slot to choose, the bottle goes in.
struct OpenCellarButton: View {
    let cellarName: String
    let isWorking: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            WorkingLabel {
                Text("Ranger dans \(cellarName)")
                    .font(.headline)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
        }
        .buttonStyle(.borderedProminent)
        .actionWorking(isWorking)
        .accessibilityIdentifier("placement-open")
    }
}

#Preview {
    VStack {
        OpenCellarButton(cellarName: "Placard", isWorking: false, onTap: {})
        OpenCellarButton(cellarName: "Placard", isWorking: true, onTap: {})
    }
    .padding()
}
