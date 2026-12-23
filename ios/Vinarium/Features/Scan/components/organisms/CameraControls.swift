import SwiftUI

/// The shutter's drawing: green once the image is sharp, pressed while it shoots.
struct ShutterMark: View {
    var isReady = false
    var isShooting = false

    var body: some View {
        Circle()
            .stroke(isReady ? .green : .white, lineWidth: 4)
            .frame(width: 72, height: 72)
            .overlay(
                Circle()
                    .fill(.white)
                    .frame(width: 60, height: 60)
                    .scaleEffect(isShooting ? 0.85 : 1)
            )
            .animation(.easeInOut(duration: 0.2), value: isReady)
            .animation(.easeInOut(duration: 0.15), value: isShooting)
    }
}

struct TorchButton: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            Image(systemName: isOn ? "bolt.fill" : "bolt.slash.fill")
                .font(.title3)
                .foregroundStyle(isOn ? .orange : .white)
                .frame(width: 44, height: 44)
                .background(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.ultraThinMaterial), in: .circle)
        }
        .accessibilityLabel("Lampe")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("scan-torch")
    }
}

#Preview {
    @Previewable @State var isOn = false
    VStack(spacing: 24) {
        TorchButton(isOn: $isOn)
        TorchButton(isOn: .constant(true))
        ShutterMark()
        ShutterMark(isReady: true)
    }
    .padding()
    .background(.gray)
}
