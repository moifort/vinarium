import SwiftUI
import UIKit

/// A photo of several bottles, from the shutter to the last bottle placed.
/// Presented full screen from the add-a-wine sheet, Premium only.
struct BottleScanScreen: View {
    /// Called once the reader leaves; `added` says whether bottles were written.
    let onFinished: (_ added: Bool) -> Void

    @State private var viewModel: BottleScanViewModel
    @State private var shouldCapture = false
    @State private var cameraState = CameraState()
    @State private var correcting: DetectedWine?

    /// The long side the bundled test photo leaves at.
    nonisolated private static let photoSide: CGFloat = 2400

    /// `cellar` is the one the scanner was opened from: the bottles go there first.
    init(
        client: BottleScanClient = .live, cellar: CellarSummary? = nil,
        onFinished: @escaping (_ added: Bool) -> Void
    ) {
        self.onFinished = onFinished
        _viewModel = State(initialValue: BottleScanViewModel(client: client, cellar: cellar))
    }

    private var isUITest: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITestPhoto")
    }

    var body: some View {
        ZStack {
            if viewModel.step == .camera {
                camera
            } else {
                NavigationStack {
                    content
                }
            }
            // Over the checklist, which waits underneath as the reader left it.
            if viewModel.step == .adding {
                NavigationStack {
                    BottleScanWaitPage(title: "Ajout en cours", looks: viewModel.keptWines.map(\.look))
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.step)
        .fullScreenCover(item: $correcting) { wine in
            NavigationStack {
                BottleCorrectionPage(wine: wine, isKept: viewModel.kept.contains(wine.id)) { action in
                    switch action {
                    case .cancel: break
                    case let .save(correction): viewModel.correct(wine.id, with: correction)
                    case .toggle: viewModel.toggle(wine.id)
                    }
                    correcting = nil
                }
            }
        }
        .alert("Ajout impossible", isPresented: $viewModel.addFailed) {
            Button("Réessayer") { Task { await viewModel.addKept() } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Les corrections sont conservées.")
        }
        .sheet(isPresented: $viewModel.paywallShown) {
            PremiumSheet(trigger: .severalBottles)
        }
        .alert("Erreur", isPresented: .init(
            get: { viewModel.error != nil },
            set: { if !$0 { viewModel.error = nil } }
        )) {
            Button("OK") { viewModel.error = nil }
        } message: {
            Text(viewModel.error ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.step {
        case .camera:
            Color.black.ignoresSafeArea()

        case .detecting:
            BottleScanWaitPage(title: "Lecture des étiquettes", looks: [], onClose: { viewModel.retake() })

        case .noResult, .unread:
            BottleScanFailurePage(reason: viewModel.step == .unread ? .unread : .noLabel) { action in
                switch action {
                case .retry: Task { await viewModel.retry() }
                case .retake: viewModel.retake()
                case .close: onFinished(false)
                }
            }

        case .checklist, .adding:
            BottleChecklistPage(
                wines: viewModel.wines,
                kept: viewModel.kept,
                maxBottles: BottleScanViewModel.maxBottles
            ) { action in
                switch action {
                case let .count(id, count): viewModel.setCount(count, of: id)
                case let .toggle(id): viewModel.toggle(id)
                case let .correct(id): correcting = viewModel.wines.first { $0.id == id }
                case .add: Task { await viewModel.addKept() }
                case .retake: viewModel.retake()
                case .close: onFinished(false)
                }
            }

        case .placing:
            if let placement = viewModel.placement {
                BottlePlacementScreen(viewModel: placement)
            }

        case .done:
            BottleScanDonePage(wines: viewModel.placement?.placedWines ?? []) { onFinished(true) }
        }
    }

    // MARK: Camera

    private var camera: some View {
        ZStack {
            CameraView(
                state: cameraState,
                shouldCapture: $shouldCapture,
                hasViewfinder: false
            ) { shot in
                Task { await viewModel.detect(jpeg: shot.jpeg) }
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Button {
                        onFinished(false)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial, in: .circle)
                    }
                    .accessibilityLabel("Fermer")
                    .accessibilityIdentifier("bottle-scan-close")
                    Spacer()
                    if cameraState.hasTorch { TorchButton(isOn: $cameraState.torchOn) }
                }
                .padding()

                Spacer()

                CameraGuidancePill(guidance: cameraState.guidance, framing: "Toutes les étiquettes de face")
                    .padding(.bottom, 16)

                Button {
                    if isUITest { loadTestImage() } else { shouldCapture = true }
                } label: {
                    ShutterMark(isReady: cameraState.guidance == .ready, isShooting: cameraState.isShooting)
                }
                .accessibilityLabel("Prendre la photo")
                .accessibilityIdentifier("bottle-scan-capture")
                .padding(.bottom, 32)
            }
        }
        .background(Color.black.ignoresSafeArea())
    }

    /// UI tests have no camera: the shutter reads the bundled label.
    private func loadTestImage() {
        Task {
            let jpeg = await Task.detached(priority: .userInitiated) {
                guard let url = Bundle.main.url(forResource: "etiquette", withExtension: "jpg"),
                      let data = try? Data(contentsOf: url),
                      let image = UIImage(data: data) else { return nil as Data? }
                return image.resized(maxDimension: Self.photoSide).jpegData(compressionQuality: 0.8)
            }.value
            guard let jpeg else { return }
            await viewModel.detect(jpeg: jpeg)
        }
    }
}

#Preview {
    BottleScanScreen(client: .preview, onFinished: { _ in })
}
