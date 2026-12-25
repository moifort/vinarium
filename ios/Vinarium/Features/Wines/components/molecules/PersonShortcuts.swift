import SwiftUI

/// Faces to tap instead of typing a name. Whoever is chosen carries a check, and a second
/// tap takes them away.
struct PersonShortcuts: View {
    let people: [TastingCompanion]
    let chosen: [String]
    let onTap: (TastingCompanion) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(people, id: \.name) { person in
                    Button { onTap(person) } label: {
                        PersonShortcut(person: person, isChosen: chosen.contains(person.name))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: person.name))
                    .accessibilityAddTraits(chosen.contains(person.name) ? .isSelected : [])
                    .accessibilityIdentifier("person-shortcut")
                }
            }
        }
        .contentMargins(.horizontal, 5, for: .scrollContent)
        .scrollIndicators(.hidden)
    }
}

private struct PersonShortcut: View {
    let person: TastingCompanion
    let isChosen: Bool

    /// The first name leads, the rest goes under it: "Jean-Claude" over "Mottet".
    private var nameParts: (first: String, rest: String) {
        let words = person.name.split(maxSplits: 1, whereSeparator: \.isWhitespace).map(String.init)
        return (words.first ?? "", words.count > 1 ? words[1] : " ")
    }

    var body: some View {
        VStack(spacing: 0) {
            CompanionAvatars(people: [person], size: 50, border: .clear)
                .overlay(alignment: .bottomTrailing) {
                    // The gap is cut out of the portrait: the card under it can be any colour.
                    Circle().frame(width: 26, height: 26).offset(x: 6.5, y: 5.5)
                        .blendMode(.destinationOut)
                        .scaleEffect(isChosen ? 1 : 0, anchor: .bottomTrailing)
                }
                .compositingGroup()
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 21, height: 21)
                        .background(.blue, in: .circle)
                        .offset(x: 4, y: 3)
                        .scaleEffect(isChosen ? 1 : 0, anchor: .bottomTrailing)
                        // The button says it is selected; the symbol would say so for everyone.
                        .accessibilityHidden(true)
                }
                .padding(.bottom, 6)
            Text(verbatim: nameParts.first)
                .fontWeight(isChosen ? .semibold : .regular)
            Text(verbatim: nameParts.rest)
                .foregroundStyle(.secondary)
        }
        .font(.caption)
        .lineLimit(1)
        .padding(.horizontal, 1)
        .frame(width: 80)
        .contentShape(.rect)
        .animation(.snappy(duration: 0.2), value: isChosen)
    }
}

#Preview {
    @Previewable @State var chosen = ["Sophie Bernard"]
    Form {
        PersonShortcuts(people: KnownPerson.previews.map(\.companion), chosen: chosen) { person in
            chosen = chosen == [person.name] ? [] : [person.name]
        }
        .listRowInsets(.horizontal, 0)
    }
}
