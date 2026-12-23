import SwiftUI

/// The cave's search field, holding tags before its text, and the tags it offers under it
/// while it is being used.
struct CaveSearchBar: View {
    let prompt: LocalizedStringResource
    @Binding var search: CaveSearch
    @Binding var isFocused: Bool
    var offer = CaveSearch.Offer()
    /// How many rows the cellars shown have, for a slot typed by its name.
    var rows = 0

    /// The last tag, picked by a first press on delete.
    @State private var selected: CaveSearchTag?
    @State private var width: CGFloat = 0

    private static let textID = "text"

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            field
                .padding(.horizontal, 20)
            if isFocused, !offer.lines.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(offer.lines, id: \.first?.family) { line($0) }
                }
                .transition(.opacity)
            }
        }
        .onChange(of: search) { _, _ in selected = nil }
    }

    // MARK: - Field

    private var field: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    TagLine(width: width) {
                        ForEach(search.tags, id: \.self) { tag in
                            tagMenu(tag)
                                .id(tag)
                                .transition(.scale(scale: 0.7).combined(with: .opacity))
                        }
                        TagTextField(
                            prompt: search.tags.isEmpty ? String(localized: prompt) : "",
                            label: String(localized: prompt),
                            text: Binding(get: { search.text }, set: edit), isFocused: $isFocused,
                            identifier: "cave-search", onDeleteBack: deleteBack, onSubmit: submit
                        )
                        .id(Self.textID)
                    }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .scrollDismissesKeyboard(.never)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                // Being typed, the text stays in sight; read back, the first tags do.
                .onChange(of: search.tags) { _, _ in
                    guard isFocused else { return }
                    withAnimation(.snappy) { proxy.scrollTo(Self.textID, anchor: .trailing) }
                }
                .onChange(of: isFocused) { _, isFocused in
                    guard let first = search.tags.first else { return }
                    withAnimation(.snappy) {
                        if isFocused { proxy.scrollTo(Self.textID, anchor: .trailing) } else { proxy.scrollTo(first, anchor: .leading) }
                    }
                }
            }
            if search.isActive {
                Button("Effacer", systemImage: "xmark.circle.fill") {
                    withAnimation(.snappy) { search = CaveSearch() }
                    isFocused = false
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
                .padding(.horizontal, -12)
                .accessibilityIdentifier("cave-search-clear")
            }
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 44)
        .background(Color(.secondarySystemFill), in: .capsule)
    }

    /// The tag's own menu: what it can be changed for, and to take it out.
    private func tagMenu(_ tag: CaveSearchTag) -> some View {
        Menu {
            ForEach(offer.alternatives[tag] ?? [], id: \.self) { other in
                Toggle(isOn: Binding(get: { other == tag }, set: { _ in
                    withAnimation(.snappy) { search.replace(tag, with: other) }
                })) {
                    menuLabel(other)
                }
            }
            Divider()
            Button("Retirer", systemImage: "trash", role: .destructive) {
                withAnimation(.snappy) { search.remove(tag) }
            }
        } label: {
            CaveSearchTagLabel(tag: tag, isSelected: selected == tag)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cave-search-tag-\(tag.identifier)")
    }

    @ViewBuilder
    private func menuLabel(_ tag: CaveSearchTag) -> some View {
        switch tag {
        case let .drink(drink):
            Label {
                Text(verbatim: tag.name)
            } icon: {
                // A menu paints its symbols in its own colour unless the image carries one.
                Image(uiImage: UIImage(systemName: "circle.fill")?
                    .withTintColor(UIColor(drink.fill), renderingMode: .alwaysOriginal) ?? UIImage())
            }
        case let .moment(moment): Label(tag.name, systemImage: moment.symbol)
        case .place: Text(verbatim: tag.name)
        }
    }

    // MARK: - Offered tags

    private func line(_ tags: [CaveSearchTag]) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    Button { add(tag) } label: {
                        CaveSearchTagLabel(tag: tag)
                            .frame(minWidth: 32, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("cave-search-offer-\(tag.identifier)")
                    .transition(.opacity)
                }
            }
        }
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.never)
    }

    // MARK: - Editing

    private func add(_ tag: CaveSearchTag) {
        withAnimation(.snappy) { search.add(tag) }
    }

    private func edit(_ text: String) {
        guard text != search.text else { return }
        search.text = text
        // A space ends a slot's name, which becomes its tag.
        if text.last?.isWhitespace == true {
            withAnimation(.snappy) { _ = search.commitPlace(rows: rows) }
        }
    }

    private func deleteBack() {
        guard let last = search.tags.last else { return }
        if selected == last {
            withAnimation(.snappy) { search.remove(last) }
        } else {
            selected = last
            AccessibilityNotification.Announcement(last.name).post()
        }
    }

    private func submit() {
        let isPlace = withAnimation(.snappy) { search.commitPlace(rows: rows) }
        if !isPlace { isFocused = false }
    }
}

extension CaveSearchTag {
    /// "red", "ready", "A02", for the tests.
    var identifier: String {
        switch self {
        case let .drink(drink): drink.rawValue
        case let .moment(moment): moment.rawValue
        case .place: position
        }
    }
}

/// The tags one after the other, the text taking what is left of the field, and never less
/// than what is written in it: past that the line scrolls.
private struct TagLine: Layout {
    let width: CGFloat
    private let spacing: CGFloat = 6
    private let leastText: CGFloat = 56

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = sizes(subviews)
        return CGSize(
            width: sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(0, sizes.count - 1)),
            height: sizes.map(\.height).max() ?? 0
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, size) in zip(subviews, sizes(subviews)) {
            subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
            x += size.width + spacing
        }
    }

    private func sizes(_ subviews: Subviews) -> [CGSize] {
        var sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        guard let text = sizes.indices.last else { return sizes }
        let tags = sizes.dropLast().reduce(0) { $0 + $1.width + spacing }
        // The caret needs a little more than the text.
        let written = tags > 0 ? sizes[text].width + 8 : 0
        sizes[text].width = max(leastText, written, width - tags)
        return sizes
    }
}

#Preview("Champ touché") {
    @Previewable @State var search = CaveSearch()
    @Previewable @State var isFocused = true
    CaveSearchBar(
        prompt: "Vin, domaine ou place (A1)", search: $search, isFocused: $isFocused,
        offer: .init(lines: [
            [.drink(.red), .drink(.white), .drink(.rosé), .drink(.sparkling)],
            [.moment(.ready), .moment(.soon), .moment(.keep)],
            [.place(row: "A", col: nil), .place(row: "B", col: nil)],
        ]),
        rows: 4
    )
}

#Preview("Étiquettes") {
    @Previewable @State var search = CaveSearch(tags: [.drink(.red), .moment(.ready), .place(row: "A", col: 2)])
    @Previewable @State var isFocused = false
    CaveSearchBar(
        prompt: "Vin, domaine ou place (A1)", search: $search, isFocused: $isFocused,
        offer: .init(alternatives: [.drink(.red): [.drink(.red), .drink(.white)]]), rows: 4
    )
}
