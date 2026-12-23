import SwiftUI

struct ChangelogListView: View {
    @State private var entries: [ChangelogVersion] = ChangelogCache.entries ?? []
    @State private var error: String?
    @State private var isLoading = ChangelogCache.entries == nil

    var body: some View {
        Group {
            if isLoading {
                LoadingStateView()
            } else if error != nil {
                // Nothing shows, and a pull tries again.
                PullToRefreshSpace()
            } else if entries.isEmpty {
                PullToRefreshSpace {
                    ContentUnavailableView("Aucune entrée", systemImage: "doc.text")
                }
            } else {
                List(entries) { entry in
                    NavigationLink {
                        ChangelogDetailView(entry: entry)
                    } label: {
                        ChangelogEntryRow(
                            version: entry.version,
                            date: entry.date,
                            summary: entry.notes.first ?? ""
                        )
                    }
                }
            }
        }
        .navigationTitle("Version & changelog")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if entries.isEmpty { await load() }
        }
        .pullToRefresh { await load() }
    }

    private func load() async {
        do {
            let fetched = try await SettingsAPI.loadChangelog()
            entries = fetched
            ChangelogCache.entries = fetched
            error = nil
        } catch {
            if entries.isEmpty {
                self.error = error.localizedDescription
            }
        }
        isLoading = false
    }
}

#Preview {
    NavigationStack {
        ChangelogListView()
    }
}
