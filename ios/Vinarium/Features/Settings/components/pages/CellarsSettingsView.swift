import SwiftUI

/// Settings > Caves: every cellar of the household, and the way to add one. A
/// second cellar is a Premium feature; one created while subscribed stays usable
/// afterwards.
struct CellarsSettingsView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @State private var cellars: [CellarSummary]
    @State private var isLoading: Bool
    @State private var error: String?
    @State private var showCreation = false
    @State private var premiumShown = false

    init(initialCellars: [CellarSummary]? = nil) {
        _cellars = State(initialValue: initialCellars ?? [])
        _isLoading = State(initialValue: initialCellars == nil)
    }

    var body: some View {
        List {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let error {
                Text(error).foregroundStyle(.red)
            } else {
                Section {
                    ForEach(cellars) { cellar in
                        NavigationLink {
                            CellarSettingsView(cellar: cellar) {
                                Task { await load() }
                            }
                        } label: {
                            SettingsRow(
                                icon: "\(cellar.symbol).fill",
                                title: "\(cellar.displayName)",
                                subtitle: cellar.isOpen
                                    ? String(localized: "\(cellar.placedCount) bouteilles")
                                    : String(localized: "\(cellar.placedCount) / \(cellar.capacity) bouteilles"),
                                tint: .brown
                            )
                        }
                        .accessibilityIdentifier("cellar-row-\(cellar.displayName)")
                    }
                }

                Section {
                    Button {
                        if subscriptions.isPremium == true {
                            showCreation = true
                        } else {
                            premiumShown = true
                        }
                    } label: {
                        Label("Ajouter une cave", systemImage: "plus")
                    }
                    .accessibilityIdentifier("add-cellar-button")
                } footer: {
                    Text("Une cave par meuble ou par pièce. Plusieurs caves sont incluses dans Vinarium Premium.")
                }
            }
        }
        .navigationTitle("Caves")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .pullToRefresh { await load() }
        .sheet(isPresented: $showCreation) {
            NewCellarView(
                onCreated: { created in cellars.append(created) },
                onPremiumRequired: {
                    showCreation = false
                    premiumShown = true
                }
            )
        }
        .sheet(isPresented: $premiumShown) {
            PremiumSheet(trigger: .moreCellars)
        }
    }

    private func load() async {
        do {
            let fetched = try await CellarAPI.cellars()
            cellars = fetched
            WineDetailCache.shared.updateCellars(fetched)
            error = nil
        } catch {
            if cellars.isEmpty {
                self.error = reportError(error)
            } else {
                _ = reportError(error)
            }
        }
        isLoading = false
    }
}

/// One cellar: its name, its grid and how full it is; resize it, delete it once empty.
/// Without slots, the number of its bottles stands for the grid.
struct CellarSettingsView: View {
    let onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cellar: CellarSummary
    @State private var name: String
    @State private var isReconfiguring = false
    @State private var showDeleteConfirmation = false
    @State private var actionError = ErrorPresenter()

    init(cellar: CellarSummary, onChanged: @escaping () -> Void) {
        self.onChanged = onChanged
        _cellar = State(initialValue: cellar)
        _name = State(initialValue: cellar.name ?? "")
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Form {
            Section("Nom") {
                TextField(String(localized: "Cave principale"), text: $name)
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.done)
                    .onSubmit { Task { await rename() } }
                    .accessibilityIdentifier("cellar-name-field")
            }
            if cellar.isOpen { openSection } else { gridSection }
            if !cellar.isPrimary {
                Section {
                    Button("Supprimer la cave", systemImage: "trash", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                    .accessibilityIdentifier("delete-cellar-button")
                } footer: {
                    Text("Seule une cave vide peut être supprimée.")
                }
            }
        }
        .navigationTitle(cellar.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert(actionError)
        .onDisappear {
            if trimmedName != (cellar.name ?? ""), !trimmedName.isEmpty {
                Task { await rename() }
            }
        }
        .confirmationDialog(
            "Supprimer cette cave ?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Supprimer", role: .destructive) {
                Task {
                    await actionError.run {
                        try await CellarAPI.delete(id: cellar.id)
                    } onSuccess: {
                        onChanged()
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $isReconfiguring) {
            CellarReconfigureView(
                rows: cellar.rows,
                cols: cellar.cols,
                zones: cellar.zones,
                cellarId: cellar.id,
                onReconfigured: { info in
                    cellar.rows = info.rows
                    cellar.cols = info.cols
                    cellar.zones = info.zones
                    cellar.capacity = info.capacity
                    cellar.placedCount = info.placedCount
                    onChanged()
                }
            )
        }
    }

    private var openSection: some View {
        Section {
            LabeledInfoRow(title: "Rangement", value: String(localized: "Sans emplacement"), icon: "square.stack.3d.up")
            LabeledInfoRow(title: "Stock", value: String(localized: "\(cellar.placedCount) bouteilles"), icon: "wineglass")
        }
    }

    private var gridSection: some View {
        Section {
            OccupancyRing(placed: cellar.placedCount, capacity: cellar.capacity)
            LabeledInfoRow(title: "Rangées", value: "\(cellar.rows)", icon: "rectangle.split.1x2")
            LabeledInfoRow(
                title: "Emplacements par rangée",
                value: "\(cellar.cols)",
                icon: "rectangle.split.3x1"
            )
            Button {
                isReconfiguring = true
            } label: {
                Label("Reconfigurer la cave", systemImage: "slider.horizontal.3")
            }
        } header: {
            Text("Grille")
        } footer: {
            Text("Choisissez un modèle du commerce ou ajustez les dimensions.")
        }
    }

    private func rename() async {
        let newName = trimmedName
        guard !newName.isEmpty, newName != cellar.name else { return }
        await actionError.run {
            cellar = try await CellarAPI.rename(id: cellar.id, name: newName)
        } onSuccess: {
            onChanged()
        }
    }
}

#Preview {
    NavigationStack {
        CellarsSettingsView()
            .environment(SubscriptionStore())
    }
}
