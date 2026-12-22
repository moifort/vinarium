import SwiftUI

/// The one gesture an empty place offers: scanning a label.
struct ScanLabelButton: View {
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Label("Scanner une étiquette", image: "tab.scan.fill")
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .foregroundStyle(Color(.systemBackground))
                .background(Color.primary, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ScanLabelButton {}
        .padding(32)
}
