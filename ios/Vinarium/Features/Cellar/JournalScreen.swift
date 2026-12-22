import SwiftUI

struct JournalScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: JournalViewModel
    @State private var filter = JournalFilter.all
    @State private var opened: DashboardHistoryEvent?
    @State private var detent = PresentationDetent.fraction(0.64)
    @State private var pagesWithoutMatches = 0
    private let onMutation: () -> Void
    private let preview: HistoryPage?

    init(preview: HistoryPage? = nil, onMutation: @escaping () -> Void = {}) {
        self.preview = preview
        self.onMutation = onMutation
        if let preview {
            _model = State(initialValue: JournalViewModel { _, _ in preview })
        } else {
            _model = State(initialValue: JournalViewModel())
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                timeline
                    .id(filter)
            }
            .background(Color(light: 0xF2F2F7, dark: 0x1C1C1E))
            .toolbar(.hidden, for: .navigationBar)
            .task { if !model.loaded { await model.reload() } }
            .onChange(of: filter) { pagesWithoutMatches = 0 }
            .pushesDetail(item: $opened) { wine in
                let initial = WineSheetPreview(history: wine)
                Group {
                    if let preview {
                        WineDetailPage(content: sampleDetail(initial, cellars: preview.cellars ?? []))
                    } else {
                        WineDetailView(wineId: wine.wineId, preview: initial, onRemoved: changed, onUpdated: changed)
                    }
                }
                .navigationTitle(Text(verbatim: wine.place.text + " · " + wine.date.formatted(date: .omitted, time: .shortened)))
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .presentationDetents([.fraction(0.64), .large], selection: $detent)
        .presentationDragIndicator(.visible)
    }

    private func sampleDetail(_ initial: WineSheetPreview, cellars: [CellarSummary]) -> WineDetailPage.Content {
        var sample = initial
        sample.showsPreliminaryDetails = true
        var content = WineDetailView.previewContent(sample, cellars: cellars)
        content.phase = .loaded
        return content
    }

    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Journal de la cave")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("journal-title")
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .background(Color(.secondarySystemFill), in: .circle)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fermer")
                .accessibilityIdentifier("journal-close")
                .padding(.trailing, -6)
            }
            Picker("Journal de la cave", selection: $filter) {
                Text("Tous").tag(JournalFilter.all)
                Text("Entrées").tag(JournalFilter.entries)
                Text("Sorties").tag(JournalFilter.exits)
            }
            .pickerStyle(.segmented)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 4)
    }

    private var timeline: some View {
        let days = model.visibleDays(filter)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                JournalEventList(days: days) { wine in
                    detent = .large
                    opened = wine
                }
                Group {
                    if model.failed {
                        VStack(spacing: 10) {
                            Text(days.isEmpty ? "Journal indisponible" : "Suite du journal indisponible")
                            Button("Réessayer") { Task { await model.retry() } }
                        }
                    } else if model.loading || !model.loaded {
                        ProgressView()
                    } else if let cursor = model.cursor {
                        if pagesWithoutMatches >= 2 {
                            Button("Voir plus") { pagesWithoutMatches = 0 }
                        } else {
                            ProgressView()
                                .id(cursor)
                                .onAppear {
                                    // A filter change must not cancel a page shared by all three filters.
                                    Task {
                                        let selected = filter
                                        await model.more()
                                        guard selected == filter else { return }
                                        let stored = model.visibleDays(filter).count
                                        pagesWithoutMatches = stored == days.count ? pagesWithoutMatches + 1 : 0
                                    }
                                }
                        }
                    } else if days.isEmpty {
                        ContentUnavailableView {
                            Label(emptyTitle, systemImage: "clock.arrow.circlepath")
                        } description: {
                            if model.days.isEmpty { Text("Les entrées et sorties de bouteilles apparaîtront ici.") }
                        } actions: {
                            if !model.days.isEmpty { Button("Tout afficher") { filter = .all } }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
        }
        .refreshable {
            pagesWithoutMatches = 0
            await model.reload()
        }
    }

    private var emptyTitle: LocalizedStringKey {
        switch filter {
        case .all: "Aucun mouvement"
        case .entries: "Aucune entrée"
        case .exits: "Aucune sortie"
        }
    }

    private func changed() {
        onMutation()
        Task { await model.reload() }
    }
}

#if DEBUG
#Preview {
    Color.clear.sheet(isPresented: .constant(true)) { JournalScreen(preview: .sample) }
}
#endif
