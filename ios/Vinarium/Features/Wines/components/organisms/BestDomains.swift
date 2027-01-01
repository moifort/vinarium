import SwiftUI

/// The producers rated best, each with the label of its best bottle.
struct BestDomains: View {
    let domains: [WinesShowcase.Domain]
    let onTapped: (WinesShowcase.Domain) -> Void

    private static let thumbnail = CGSize(width: 54, height: 60)

    var body: some View {
        VStack(spacing: 0) {
            ForEach(domains) { domain in
                Button { onTapped(domain) } label: { row(domain) }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottomTrailing) {
                        if domain != domains.last { Divider().padding(.leading, 66) }
                    }
                    .accessibilityIdentifier("wines-domain")
            }
        }
        .background(Color(.secondarySystemBackground))
        .clipShape(.rect(cornerRadius: 20))
    }

    private func row(_ domain: WinesShowcase.Domain) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: domain.name)
                    .font(.system(size: 16, weight: .semibold))
                    .tracking(-0.4)
                HStack(spacing: 4) {
                    Text("\(domain.count) vins")
                    if let region = domain.region {
                        Text(verbatim: "·").accessibilityHidden(true)
                        Text(verbatim: region)
                    }
                }
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            AverageRating(average: domain.average, size: 14)
        }
        .padding(.leading, 66)
        .padding(.trailing, 14)
        .frame(height: Self.thumbnail.height)
        .background(alignment: .leading) { BottleThumbnail(bottle: domain.bottle, size: Self.thumbnail, height: 140) }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    BestDomains(domains: WinesShowcase.preview.domains) { _ in }
        .padding(20)
}
