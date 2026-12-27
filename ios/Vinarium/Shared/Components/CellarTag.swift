import SwiftUI
import os

/// The same ticket marks a named cellar in the journal, on Home and in a wine's history.
struct CellarTag: View {
    let name: String
    var cellarID: String? = nil
    /// Beside a slot's large tag.
    var large = false

    var body: some View {
        let color = CellarTagPalette.shared.color(for: cellarID, name: name, cellars: WineDetailCache.shared.latestCellars)
        HStack(spacing: large ? 5 : 4) {
            Circle().frame(width: large ? 4 : 3.6, height: large ? 4 : 3.6)
            Text(verbatim: name)
                .font(.system(size: large ? 14 : 12, weight: .regular))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.leading, large ? 11 : 8.5)
        .padding(.trailing, large ? 8 : 6.5)
        .frame(height: large ? 26 : 20)
        .background(Color(hex: color), in: Ticket(point: large ? 11 : 8.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name))
    }

    private struct Ticket: Shape {
        /// How far the tip reaches before the body.
        let point: CGFloat

        func path(in rect: CGRect) -> Path {
            let radius = 3.5
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX + point, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius), control: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + point, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }
}

struct CellarTagPalette: Sendable {
    static let shared = Self(cache: SnapshotCache("cellar-tag-colors", version: 1))

    let cache: SnapshotCache<[String: Int]>
    private let assignments = OSAllocatedUnfairLock<[String: Int]?>(initialState: nil)

    // The four core colors come first. Larger households have up to ten cellars.
    private static let palette: [UInt32] = [
        0xA75416, 0x087567, 0x7952AD, 0x2666A3, 0x9E4467,
        0x506D2E, 0x55539C, 0x98513A, 0x336C7B, 0x725F28,
    ]

    /// Keep a cellar's color through additions, deletions, renames and cold
    /// starts. Only new IDs are assigned, and the snapshot never contains names.
    func color(for cellarID: String?, name: String, cellars: [CellarSummary]) -> UInt32 {
        guard let id = cellarID ?? cellars.first(where: { $0.displayName == name })?.id else {
            return Self.palette[Self.preferred(name)]
        }
        return assignments.withLock { state in
            if state == nil { state = cache.read() ?? [:] }
            var slots = state ?? [:]
            let active = Set(cellars.map(\.id)).union([id])
            let newIDs = active.filter { slots[$0] == nil }
            if !newIDs.isEmpty {
                // Older, deleted cellars may still appear in the journal. Only
                // reuse their colors once the active cellars need all ten.
                var used = Set(slots.values)
                for key in newIDs.sorted() {
                    if used.count >= Self.palette.count { used = Set(active.compactMap { slots[$0] }) }
                    let start = Self.preferred(key)
                    let choices = (0..<Self.palette.count).map { (start + $0) % Self.palette.count }
                    let slot = choices.first { !used.contains($0) } ?? start
                    slots[key] = slot
                    used.insert(slot)
                }
                state = slots
                cache.write(slots)
            }
            guard let slot = slots[id], Self.palette.indices.contains(slot) else { return Self.palette[Self.preferred(id)] }
            return Self.palette[slot]
        }
    }

    func clear() {
        assignments.withLock { state in
            state = nil
            cache.remove()
        }
    }

    // FNV-1a is deterministic across launches. Swift's hashValue is randomized.
    private static func preferred(_ key: String) -> Int {
        let hash = key.lowercased().utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        return Int((hash ^ (hash >> 6)) % 4)
    }
}

#Preview {
    HStack {
        ForEach(["Placard", "Cave du bas", "Garage", "Réserve"], id: \.self) { CellarTag(name: $0) }
    }
    CellarTag(name: "Cave du bas", large: true)
}
