import SwiftUI

/// A drink rated high that costs little: its bottle, its price and its stars.
struct BargainCard: View {
    let bargain: WinesShowcase.Bargain
    let onTapped: () -> Void

    private var bottle: WinesShowcase.Bottle { bargain.bottle }

    var body: some View {
        Button(action: onTapped) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: bottle.name)
                    .font(.system(size: 16, weight: .semibold))
                    .tracking(-0.4)
                if let subtitle = bottle.subtitle {
                    Text(verbatim: subtitle)
                        .font(.system(size: 13))
                        .tracking(-0.2)
                        .opacity(0.8)
                }
                HStack(spacing: 1) {
                    ForEach(0..<bargain.stars, id: \.self) { _ in Image(systemName: "star.fill") }
                }
                .font(.system(size: 12))
                .foregroundStyle(Color(light: 0x8B2442, dark: 0xFFD60A))
                .frame(height: 20)
                .padding(.top, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Note : \(bargain.stars) sur \(5)"))
            }
            .lineLimit(1)
            .padding(EdgeInsets(top: 0, leading: 13, bottom: 11, trailing: 8))
            .frame(width: 160, height: 214, alignment: .bottomLeading)
            .background {
                TiltedBottle(
                    bottle: bottle, height: bottle.beverageType == .wine ? 236 : 204, center: CGPoint(x: 37, y: 96)
                )
                .mask {
                    LinearGradient(
                        stops: [.init(color: .black, location: 0.46), .init(color: .clear, location: 0.67)],
                        startPoint: .top, endPoint: .bottom
                    )
                }
            }
            .overlay(alignment: .topTrailing) {
                if let price = HomeWineList.Item.priceTag(bottle.price) {
                    PriceTag(content: .price(price)).padding(.top, 12)
                }
            }
            .background { HomeWineBackdrop(tint: bottle.tint, square: true) }
            .clipShape(.rect(cornerRadius: 16))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wines-bargain")
    }
}

#Preview {
    ScrollView(.horizontal) {
        HStack { ForEach(WinesShowcase.preview.bargains) { BargainCard(bargain: $0) {} } }
            .padding(20)
    }
}
