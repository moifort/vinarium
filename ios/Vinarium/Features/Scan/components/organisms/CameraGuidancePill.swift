import SwiftUI

/// The one thing to do before the photo, or that it can be taken.
struct CameraGuidancePill: View {
    let guidance: CameraGuidance
    /// What to frame, while nothing else needs saying.
    let framing: LocalizedStringKey

    var body: some View {
        HStack(spacing: 6) {
            if let icon {
                Image(systemName: icon.name)
                    .foregroundStyle(icon.color)
                    .accessibilityHidden(true)
            }
            Text(message)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .font(.subheadline.weight(.semibold))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: .capsule)
        .environment(\.colorScheme, .dark)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("scan-guidance")
        .sensoryFeedback(.impact(weight: .light), trigger: guidance) { _, new in new == .ready }
    }

    private var message: LocalizedStringKey {
        switch guidance {
        case .framing: framing
        case .tooDark: "Trop sombre"
        case .glare: "Trop de reflets"
        case .moving: "Image instable"
        case .ready: "Image nette"
        }
    }

    private var icon: (name: String, color: Color)? {
        switch guidance {
        case .framing: nil
        case .tooDark: ("bolt.fill", .yellow)
        case .glare: ("sun.max.fill", .yellow)
        case .moving: ("hand.raised.fill", .yellow)
        case .ready: ("checkmark.circle.fill", .green)
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        CameraGuidancePill(guidance: .framing, framing: "Bouteille entière dans le cadre")
        CameraGuidancePill(guidance: .tooDark, framing: "")
        CameraGuidancePill(guidance: .glare, framing: "")
        CameraGuidancePill(guidance: .moving, framing: "")
        CameraGuidancePill(guidance: .ready, framing: "")
    }
    .padding()
    .background(.gray)
}
