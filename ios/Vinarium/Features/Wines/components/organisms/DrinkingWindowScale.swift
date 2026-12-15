import SwiftUI

/// The drinking window as a track: wine red where the wine is at its best, fading at
/// both ends, a dot on this year, the first and last years under the ends and this
/// year under the dot. Above it, the title and the state in words ("Prêt à boire"),
/// so the colour never says it alone.
struct DrinkingWindowScale: View {
    let from: Int
    let until: Int
    var year: Int = Calendar.current.component(.year, from: .now)

    /// Where this year falls on the track, from 0 to 1.
    private var marker: CGFloat {
        guard until > from else { return year >= until ? 1 : 0 }
        return min(max(CGFloat(year - from) / CGFloat(until - from), 0), 1)
    }

    private var state: Text {
        if year < from { Text("À partir de \(String(from))") }
        else if year > until { Text("À boire sans tarder") }
        else { Text("Prêt à boire") }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Dégustation")
                    .font(.system(size: 19, weight: .semibold))
                    .tracking(-0.5)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                state
                    .font(.system(size: 15, weight: .medium))
                    .tracking(-0.3)
                    .foregroundStyle(Color.wineInk)
            }
            track
                .padding(.top, 25)
                .padding(.horizontal, 4)
            years
                .padding(.top, 11)
                .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .combine)
    }

    private var track: some View {
        GeometryReader { proxy in
            let x = proxy.size.width * marker
            Capsule()
                .fill(LinearGradient(
                    stops: [
                        .init(color: .wineWash, location: 0),
                        .init(color: .wine, location: marker),
                        .init(color: .wineWash, location: 1),
                    ],
                    startPoint: .leading, endPoint: .trailing
                ))
            Circle()
                .fill(Color.wine)
                .frame(width: 11, height: 11)
                .padding(3)
                .background(Color(.systemBackground), in: .circle)
                .shadow(color: Color(hex: 0x39101B).opacity(0.27), radius: 2, y: 1)
                .position(x: x, y: proxy.size.height / 2)
        }
        .frame(height: 7)
    }

    /// The ends' years, and this year under the dot; an end too close to the dot
    /// gives way to it.
    private var years: some View {
        GeometryReader { proxy in
            let x = proxy.size.width * marker
            ZStack(alignment: .topLeading) {
                if marker > 0.14 {
                    Text(verbatim: String(from)).frame(maxWidth: .infinity, alignment: .leading)
                }
                if marker < 0.86 {
                    Text(verbatim: String(until)).frame(maxWidth: .infinity, alignment: .trailing)
                }
                Text(verbatim: String(year))
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .fixedSize()
                    .position(x: x, y: 9)
            }
        }
        .frame(height: 18)
        .font(.system(size: 14))
        .monospacedDigit()
        .foregroundStyle(.secondary)
    }
}

#Preview {
    VStack(spacing: 40) {
        DrinkingWindowScale(from: 2021, until: 2034, year: 2026)
        DrinkingWindowScale(from: 2028, until: 2035, year: 2026)
        DrinkingWindowScale(from: 2018, until: 2024, year: 2026)
    }
    .padding(24)
}
