@preconcurrency import AVFoundation
import SwiftUI

/// The live camera. It meters, focuses and advises on the part of the image where
/// the label stands, and hands back the photo cut to the viewfinder.
struct CameraView: UIViewControllerRepresentable {
    let state: CameraState
    @Binding var shouldCapture: Bool
    /// The bottle stands in the viewfinder: the photo is cut around it. Otherwise
    /// the whole view matters and leaves as it is.
    var hasViewfinder = true
    /// Hand back the shot at full size too, for what is kept on the phone.
    var keepsOriginal = false
    let onCapture: @MainActor (CameraShot) -> Void

    func makeUIViewController(context: Context) -> CameraViewController {
        CameraViewController(
            state: state, hasViewfinder: hasViewfinder, keepsOriginal: keepsOriginal, onCapture: onCapture
        )
    }

    func updateUIViewController(_ uiViewController: CameraViewController, context: Context) {
        uiViewController.setTorch(state.torchOn)
        if shouldCapture {
            uiViewController.capturePhoto()
            DispatchQueue.main.async { shouldCapture = false }
        }
    }

    /// The camera must not outlive the view: releasing the controller is not
    /// enough to guarantee the hardware is freed, so the session is closed here.
    static func dismantleUIViewController(_ uiViewController: CameraViewController, coordinator: ()) {
        uiViewController.tearDown()
    }
}

nonisolated struct CameraShot: Sendable {
    /// Sized for the reading.
    let jpeg: Data
    /// The same framing with every pixel of the sensor.
    let original: Data?
}

@MainActor
final class CameraViewController: UIViewController {
    private let state: CameraState
    private let hasViewfinder: Bool
    private let onCapture: @MainActor (CameraShot) -> Void

    private let captureSession = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let frameOutput = AVCaptureVideoDataOutput()
    private var camera: AVCaptureDevice?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let delegateHandler: PhotoCaptureDelegate
    private let frameReader = FrameReader()
    /// Opening and closing a session blocks its caller, and both must stay
    /// ordered: they run one after the other on this queue, never on the main one.
    private let sessionQueue = DispatchQueue(label: "vinarium.camera.session", qos: .userInitiated)

    init(
        state: CameraState, hasViewfinder: Bool, keepsOriginal: Bool,
        onCapture: @escaping @MainActor (CameraShot) -> Void
    ) {
        self.state = state
        self.hasViewfinder = hasViewfinder
        self.onCapture = onCapture
        // One label reads fine at 2400 px once the scene around it is gone; a
        // dozen bottles take every pixel, still well under the server's 10 MB.
        delegateHandler = PhotoCaptureDelegate(
            maxDimension: hasViewfinder ? 2400 : 4032, keepsOriginal: keepsOriginal
        )
        super.init(nibName: nil, bundle: nil)
        state.guidance = .framing
        state.torchOn = false
        state.isShooting = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        delegateHandler.viewController = self
        frameReader.viewController = self
        setupCamera()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        openSession()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
        aim()
    }

    /// Where the label is expected, in the view.
    private var labelZone: CGRect {
        guard hasViewfinder else { return view.bounds.insetBy(dx: view.bounds.width * 0.1, dy: view.bounds.height * 0.2) }
        let frame = ViewfinderOverlay.frame(in: view.bounds.size)
        return CGRect(
            x: frame.minX + frame.width * 0.2, y: frame.minY + frame.height * 0.4,
            width: frame.width * 0.6, height: frame.height * 0.5
        )
    }

    /// Focuses, exposes and advises on the label rather than on the wall behind it.
    /// The layer converts to the sensor's coordinates only once the stream is up.
    private func aim() {
        guard let previewLayer, let camera, captureSession.isRunning, !view.bounds.isEmpty else { return }
        let zone = labelZone
        frameReader.region = previewLayer.metadataOutputRectConverted(fromLayerRect: zone)
        let point = previewLayer.captureDevicePointConverted(fromLayerPoint: CGPoint(x: zone.midX, y: zone.midY))
        sessionQueue.async {
            guard (try? camera.lockForConfiguration()) != nil else { return }
            defer { camera.unlockForConfiguration() }
            if camera.isFocusPointOfInterestSupported { camera.focusPointOfInterest = point }
            if camera.isFocusModeSupported(.continuousAutoFocus) { camera.focusMode = .continuousAutoFocus }
            if camera.isExposurePointOfInterestSupported { camera.exposurePointOfInterest = point }
            if camera.isExposureModeSupported(.continuousAutoExposure) { camera.exposureMode = .continuousAutoExposure }
        }
    }

    /// A camera made of several lenses moves to the ultra wide one by itself when the
    /// bottle is too close for the main one: that is where macro comes from.
    private static func bestCamera() -> AVCaptureDevice? {
        [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera].lazy
            .compactMap { AVCaptureDevice.default($0, for: .video, position: .back) }
            .first
    }

    private func setupCamera() {
        captureSession.sessionPreset = .photo

        guard let camera = Self.bestCamera(),
              let input = try? AVCaptureDeviceInput(device: camera),
              captureSession.canAddInput(input),
              captureSession.canAddOutput(photoOutput) else { return }

        captureSession.addInput(input)
        captureSession.addOutput(photoOutput)
        photoOutput.maxPhotoQualityPrioritization = .quality

        frameOutput.alwaysDiscardsLateVideoFrames = true
        frameOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        ]
        frameOutput.setSampleBufferDelegate(frameReader, queue: frameReader.queue)
        // Without it the camera still works, it only stops advising.
        if captureSession.canAddOutput(frameOutput) { captureSession.addOutput(frameOutput) }

        // Those cameras start on the ultra wide lens: back to the main one.
        if let main = camera.virtualDeviceSwitchOverVideoZoomFactors.first,
           (try? camera.lockForConfiguration()) != nil {
            camera.videoZoomFactor = CGFloat(truncating: main)
            camera.unlockForConfiguration()
        }
        self.camera = camera
        frameReader.camera = camera
        state.hasTorch = camera.hasTorch
        // Leaving the app puts the torch out: the button follows.
        NotificationCenter.default.addObserver(
            self, selector: #selector(torchWentOut),
            name: AVCaptureSession.wasInterruptedNotification, object: captureSession
        )

        let preview = AVCaptureVideoPreviewLayer(session: captureSession)
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        self.previewLayer = preview

        openSession()
    }

    /// Shoots once the image is sharp and still, within half a second: past that
    /// the photo is taken as it is, the shutter never refuses.
    func capturePhoto() {
        // Shooting through a closed session raises: a tap landing after the stream
        // was cut, or before it is up, is simply ignored.
        guard captureSession.isRunning, !state.isShooting else { return }
        state.isShooting = true
        Task {
            for _ in 0..<10 where camera?.isAdjustingFocus == true || state.guidance == .moving {
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard captureSession.isRunning, let previewLayer else {
                state.isShooting = false
                return
            }
            if hasViewfinder {
                delegateHandler.cut = previewLayer.metadataOutputRectConverted(
                    fromLayerRect: ViewfinderOverlay.photoFrame(in: view.bounds.size)
                )
            }
            let settings = AVCapturePhotoSettings()
            settings.photoQualityPrioritization = .quality
            photoOutput.capturePhoto(with: settings, delegate: delegateHandler)
        }
    }

    func handleCapturedPhoto(_ shot: CameraShot?) {
        state.isShooting = false
        guard let shot else { return }
        // The shot is in: the analysis that follows has no use for a live camera,
        // so the stream is closed right away rather than at the end of the flow.
        closeSession()
        onCapture(shot)
    }

    @objc private func torchWentOut() {
        state.torchOn = false
    }

    func show(_ guidance: CameraGuidance) {
        if state.guidance != guidance { state.guidance = guidance }
    }

    /// Never lit on its own: glass sends the light straight back.
    func setTorch(_ on: Bool) {
        guard let camera, camera.hasTorch, captureSession.isRunning else { return }
        sessionQueue.async {
            guard camera.isTorchActive != on, camera.isTorchAvailable,
                  (try? camera.lockForConfiguration()) != nil else { return }
            defer { camera.unlockForConfiguration() }
            if on { try? camera.setTorchModeOn(level: 0.5) } else { camera.torchMode = .off }
        }
    }

    func openSession() {
        let session = captureSession
        sessionQueue.async { [weak self] in
            // Nothing to open on a device without a usable camera: `setupCamera`
            // bailed out before wiring an input, and running empty logs for nothing.
            guard !session.isRunning, !session.inputs.isEmpty else { return }
            session.startRunning()
            Task { @MainActor in self?.aim() }
        }
    }

    func closeSession() {
        let session = captureSession
        sessionQueue.async {
            guard session.isRunning else { return }
            session.stopRunning()
        }
    }

    /// Leaving the screen: a preview layer still attached to its session reconfigures
    /// that session when it is deallocated, synchronously, on whichever thread drops it
    /// last, which was the main one, freezing the app for seconds. The layer leaves the
    /// view here and is detached from its session on the session queue, after the stream
    /// is stopped, so its release has nothing left to reconfigure.
    func tearDown() {
        let session = captureSession
        let preview = previewLayer.map(DetachedPreview.init)
        previewLayer?.removeFromSuperlayer()
        previewLayer = nil
        sessionQueue.async {
            if session.isRunning { session.stopRunning() }
            preview?.layer.session = nil
        }
    }
}

/// Carries the preview layer to the session queue for its detachment; nothing else
/// touches it once it has left the view.
private struct DetachedPreview: @unchecked Sendable {
    let layer: AVCaptureVideoPreviewLayer
}

final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    @MainActor weak var viewController: CameraViewController?
    /// What to keep of the photo, normalized to the sensor. Set before each shot,
    /// one at a time, and only read by the shot it was set for.
    nonisolated(unsafe) var cut: CGRect?
    private let maxDimension: CGFloat
    private let keepsOriginal: Bool

    init(maxDimension: CGFloat, keepsOriginal: Bool) {
        self.maxDimension = maxDimension
        self.keepsOriginal = keepsOriginal
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let shot = photo.fileDataRepresentation().flatMap(shot)
        Task { @MainActor in
            self.viewController?.handleCapturedPhoto(shot)
        }
    }

    private func shot(from data: Data) -> CameraShot? {
        guard let image = UIImage(data: data)?.cut(toSensorRect: cut),
              let jpeg = image.upright(maxDimension: maxDimension).jpegData(compressionQuality: 0.8)
        else { return nil }
        return CameraShot(
            jpeg: jpeg,
            original: keepsOriginal ? image.upright(maxDimension: .infinity).jpegData(compressionQuality: 0.9) : nil
        )
    }
}

/// Looks at a few frames a second and sends what they say to the controller.
final class FrameReader: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "vinarium.camera.frames", qos: .utility)
    @MainActor weak var viewController: CameraViewController?
    /// Set once, before the stream opens.
    nonisolated(unsafe) var camera: AVCaptureDevice?

    private let lock = NSLock()
    nonisolated(unsafe) private var lockedRegion: CGRect?
    /// The part of the frame to look at, normalized to the sensor.
    var region: CGRect? {
        get { lock.withLock { lockedRegion } }
        set { lock.withLock { lockedRegion = newValue } }
    }

    // Touched on `queue` only.
    private var meter = FrameMeter()
    private var guide = CameraGuide()
    private var lastLook = CMTime.zero

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let time = sampleBuffer.presentationTimeStamp
        guard (time - lastLook).seconds > 0.15, let region, let camera,
              let buffer = sampleBuffer.imageBuffer else { return }
        lastLook = time

        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) else { return }
        let aperture = Double(camera.lensAperture)
        let light = log2(aperture * aperture / max(camera.exposureDuration.seconds, 1e-6) * 100 / Double(max(camera.iso, 1)))
        guard let reading = meter.measure(
            base.assumingMemoryBound(to: UInt8.self),
            width: CVPixelBufferGetWidthOfPlane(buffer, 0),
            height: CVPixelBufferGetHeightOfPlane(buffer, 0),
            bytesPerRow: CVPixelBufferGetBytesPerRowOfPlane(buffer, 0),
            region: region, light: light, isFocusing: camera.isAdjustingFocus
        ) else { return }
        let shown = guide.read(reading.guidance)
        Task { @MainActor in self.viewController?.show(shown) }
    }
}

extension UIImage {
    /// The preview gives its rectangles on the sensor, which lies on its side: the
    /// pixels of a photo do too, unless something already turned them upright.
    nonisolated func cut(toSensorRect rect: CGRect?) -> UIImage {
        guard let rect, let cgImage else { return self }
        let onPixels = cgImage.width >= cgImage.height
            ? rect
            : CGRect(x: 1 - rect.maxY, y: rect.minX, width: rect.height, height: rect.width)
        let bounds = CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height)
        let area = onPixels
            .applying(CGAffineTransform(scaleX: bounds.width, y: bounds.height))
            .integral.intersection(bounds)
        guard !area.isNull, !area.isEmpty, let part = cgImage.cropping(to: area) else { return self }
        return UIImage(cgImage: part, scale: 1, orientation: imageOrientation)
    }

    /// Turned upright and brought down to `maxDimension` real pixels, never up.
    nonisolated func upright(maxDimension: CGFloat) -> UIImage {
        let pixels = CGSize(width: size.width * scale, height: size.height * scale)
        let ratio = min(1, maxDimension / max(pixels.width, pixels.height, 1))
        let target = CGSize(width: (pixels.width * ratio).rounded(), height: (pixels.height * ratio).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
