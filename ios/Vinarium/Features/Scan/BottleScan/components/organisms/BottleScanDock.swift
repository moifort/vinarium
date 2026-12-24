import SwiftUI

/// What the page offers next, at its foot: the wine button, a link under it when there
/// is another way out, over a fade the content slides under.
struct BottleScanDock: View {
    struct Link {
        let title: LocalizedStringKey
        let id: String
        let action: () -> Void
    }

    /// A line that explains why the button waits.
    var warning: LocalizedStringKey? = nil
    /// Nil leaves the link alone.
    var title: LocalizedStringKey? = nil
    var id = ""
    var isEnabled = true
    var isWorking = false
    var link: Link? = nil
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 3) {
            if let warning {
                Text(warning)
                    .font(.subheadline)
                    .foregroundStyle(Color.scanWarning)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 6)
            }
            if let title {
                Button(action: action) {
                    WorkingLabel {
                        Text(title)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                    }
                    .frame(maxWidth: .infinity, minHeight: 53)
                    .foregroundStyle(Color.wineButtonInk)
                    .background(Color.wineButton, in: .capsule)
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .actionWorking(isWorking)
                .disabled(!isEnabled)
                .accessibilityIdentifier(id)
            }
            if let link {
                Button(action: link.action) {
                    Text(link.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Color.wineInk)
                        .frame(minWidth: 44, minHeight: 44)
                        .padding(.horizontal, 16)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .allowsHitTesting(!isWorking)
                .accessibilityIdentifier(link.id)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, link == nil ? 8 : 0)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(
                stops: [
                    .init(color: Color(.systemBackground).opacity(0), location: 0),
                    .init(color: Color(.systemBackground), location: 0.25),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

extension Color {
    /// The ink and the ground of what needs the reader's eye before the add.
    static let scanWarning = Color(light: 0x995011, dark: 0xFFB96F)
    static let scanWarningGround = Color(light: 0xFFF4E5, dark: 0x372617)
}

#Preview {
    VStack {
        BottleScanDock(title: "Ajouter \(7) bouteilles")
        BottleScanDock(title: "Placer en \("A02")", isWorking: true, link: .init(title: "Plus tard", id: "later") {})
        BottleScanDock(
            warning: "\(60) bouteilles au plus par ajout : \(1) à retirer", title: "Ajouter \(61) bouteilles", isEnabled: false
        )
    }
}
