import SwiftUI

/// The waiting step of the AI analysis, presented as a sheet over the camera: the
/// garnet `GrenatOrb` on an `.ultraThinMaterial` scrim with its message. The material
/// follows the system appearance instead of forcing black, and the orb's transparent
/// canvas floats on it; the title tucks into the canvas margin under the sphere, as in
/// the mockup. Purely presentational.
struct ScanAnalyzingPage: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                GrenatOrb()

                VStack(spacing: 10) {
                    Text("Analyse en cours")
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text("Identification de l'étiquette...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(.top, -17)
            }
        }
    }
}

#Preview("Light") {
    Color(.systemBackground)
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            ScanAnalyzingPage()
        }
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    Color(.systemBackground)
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            ScanAnalyzingPage()
        }
        .preferredColorScheme(.dark)
}
