import SwiftUI

/// The wine case the photo showed, and how many bottles it adds; asked when nothing on the
/// case says so.
struct ScanCaseCard: View {
    /// Nil until the reader says how many.
    let bottles: Int?
    let maxBottles: Int
    let onCount: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    CaseTag()
                    Text(bottles == nil ? "Combien de bouteilles ?" : "Bouteilles")
                        .font(.headline)
                }
                Spacer(minLength: 0)
                if let bottles {
                    BottleCountStepper(
                        count: bottles, minCount: 1, maxCount: maxBottles, ground: Color(.systemBackground),
                        onCount: onCount
                    )
                }
            }
            if bottles == nil {
                CaseSizeChoices(ground: Color(.systemBackground), onCount: onCount)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 17))
    }
}

#Preview {
    VStack {
        ScanCaseCard(bottles: 6, maxBottles: 60, onCount: { _ in })
        ScanCaseCard(bottles: nil, maxBottles: 60, onCount: { _ in })
    }
    .padding()
}
