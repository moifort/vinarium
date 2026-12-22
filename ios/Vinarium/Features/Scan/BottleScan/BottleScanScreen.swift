import SwiftUI
import UIKit

/// A photo of several bottles, from the shutter to the last bottle placed.
/// Presented full screen from the add-a-wine sheet, Premium only.
struct BottleScanScreen: View {
    /// The cellar the scanner was opened from: every bottle goes there.
    let cellar: CellarSummary?
    /// Called once the reader leaves; `added` says whether bottles were written.
    let onFinished: (_ added: Bool) -> Void

    @State private var viewModel: BottleScanViewModel
    @State private var shouldCapture = false
    @State private var cameraState = CameraState()
    @State private var correcting: DetectedWine?

    /// The long side the bundled test photo leaves at.
    nonisolated private static let photoSide: CGFloat = 2400

    init(
        client: BottleScanClient = .live, cellar: CellarSummary? = nil,
        onFinished: @escaping (_ added: Bool) -> Void
    ) {
        self.cellar = cellar
        self.onFinished = onFinished
        _viewModel = State(initialValue: BottleScanViewModel(client: client))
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
            if viewModel.step == .detecting || viewModel.step == .adding {
                ScanAnalyzingPage()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.step)
        .sheet(item: $correcting) { wine in
            BottleCorrectionSheet(
                name: wine.label.name,
                producer: wine.label.domain,
                vintage: wine.label.vintage,
                color: wine.label.color,
                showsColor: wine.label.beverageType == .wine
            ) { name, producer, vintage, color in
                viewModel.correct(wine.id, name: name, domain: producer, vintage: vintage, color: color)
            }
            .presentationDetents([.medium, .large])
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
        case .camera, .detecting:
            Color.black.ignoresSafeArea()

        case .noResult:
            ScanNoResultPage(fromDescription: false, onClose: { viewModel.retake() })

        case .checklist, .adding:
            BottleChecklistPage(
                wines: viewModel.wines,
                kept: viewModel.kept,
                thumbnails: viewModel.thumbnails,
                maxBottles: BottleScanViewModel.maxBottles
            ) { action in
                switch action {
                case let .toggle(id): viewModel.toggle(id)
                case let .count(id, count): viewModel.setCount(count, of: id)
                case let .correct(id): correcting = viewModel.wines.first { $0.id == id }
                case .add: Task { await viewModel.addKept() }
                case .retake: viewModel.retake()
                case .close: onFinished(false)
                }
            }

        case .placing:
            if let bottle = viewModel.currentBottle {
                CellarPlacementView(
                    wineId: bottle.id,
                    wineName: bottle.name,
                    beverageType: bottle.beverageType,
                    wineColor: bottle.color,
                    wineVintage: bottle.vintage,
                    cellar: cellar,
                    onCancel: { viewModel.stopPlacing() },
                    progress: viewModel.progress,
                    onLater: { viewModel.later() }
                ) { position in
                    viewModel.placed(at: position)
                }
                // A fresh grid for every bottle: the slot just taken is gone.
                .id(bottle.id)
                .transition(.opacity)
            }

        case .done:
            BottleScanDonePage(
                wines: viewModel.placedWines,
                placed: viewModel.placedCount,
                later: viewModel.laterCount
            ) {
                onFinished(true)
            }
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
