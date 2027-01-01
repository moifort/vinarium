import CoreImage.CIFilterBuiltins
import SwiftUI

/// A photograph filling a small card, drawn once at the card's size: a shelf of them would
/// otherwise keep full-screen pictures in memory and blur them again on every frame. Its
/// sky and ground stand in until it is read.
struct LandscapeFill: View {
    let landscape: BeverageArtwork.Landscape?
    var framing = Framing()
    /// Melts the lower part into its own blur, for white words: wholly up to the first
    /// height, not at all from the second, counted from the bottom.
    var captionBlur: ClosedRange<CGFloat>?

    /// Under three lines of words.
    static let tallCaption: ClosedRange<CGFloat> = 0.48...0.74

    /// Which part of the picture the card shows, once the picture covers it.
    struct Framing: Hashable, Sendable {
        var zoom: CGFloat = 1
        var flipped = false
        /// Where the picture sits on what overflows: 0 its leading or top edge, 1 the other.
        var anchor = UnitPoint.center
        /// A shift on top of that, in card sizes.
        var shift = CGSize.zero
    }

    @State private var drawn: (request: Request, image: UIImage)?
    @Environment(\.displayScale) private var displayScale

    private struct Request: Hashable, Sendable {
        let file: String?
        let size: CGSize
        let scale: CGFloat
        let framing: Framing
        let captionBlur: ClosedRange<CGFloat>?
    }

    var body: some View {
        GeometryReader { geometry in
            let request = Request(
                file: landscape?.file, size: geometry.size, scale: displayScale, framing: framing, captionBlur: captionBlur
            )
            ZStack {
                LinearGradient(
                    colors: [landscape?.skyColor ?? Color(hex: 0xA3C2E5), landscape?.groundColor ?? Color(hex: 0x22220B)],
                    startPoint: .top, endPoint: .bottom
                )
                if let drawn, drawn.request.file == request.file {
                    Image(uiImage: drawn.image).resizable()
                }
            }
            .task(id: request) {
                guard drawn?.request != request, let image = await Self.draw(request), !Task.isCancelled else { return }
                drawn = (request, image)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @concurrent private static func draw(_ request: Request) async -> UIImage? {
        let (size, framing) = (request.size, request.framing)
        guard size.width > 0, size.height > 0, let file = request.file,
              let url = Bundle.main.url(forResource: file, withExtension: nil),
              let picture = UIImage(contentsOfFile: url.path)
        else { return nil }
        let cover = max(size.width / picture.size.width, size.height / picture.size.height) * framing.zoom
        let width = picture.size.width * cover, height = picture.size.height * cover
        let frame = CGRect(
            x: (size.width - width) * framing.anchor.x + size.width * framing.shift.width,
            y: (size.height - height) * framing.anchor.y + size.height * framing.shift.height,
            width: width, height: height
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = request.scale
        format.opaque = true
        format.preferredRange = .standard
        let card = UIGraphicsImageRenderer(size: size, format: format).image { context in
            if framing.flipped {
                context.cgContext.translateBy(x: frame.midX * 2, y: 0)
                context.cgContext.scaleBy(x: -1, y: 1)
            }
            // One point over each edge: a width that falls between two pixels would leave
            // the last column half black.
            picture.draw(in: frame.insetBy(dx: -1, dy: -1))
        }
        return request.captionBlur.map { blurringCaption(of: card, under: $0) } ?? card
    }

    private nonisolated static func blurringCaption(of card: UIImage, under height: ClosedRange<CGFloat>) -> UIImage {
        guard let bitmap = card.cgImage else { return card }
        let sharp = CIImage(cgImage: bitmap)
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = sharp.clampedToExtent()
        blur.radius = Float(14 * card.scale)
        let dim = CIFilter.colorMatrix()
        dim.inputImage = blur.outputImage
        dim.rVector = CIVector(x: 0.72, y: 0, z: 0, w: 0)
        dim.gVector = CIVector(x: 0, y: 0.72, z: 0, w: 0)
        dim.bVector = CIVector(x: 0, y: 0, z: 0.72, w: 0)
        // Core Image counts from the bottom.
        let mask = CIFilter.linearGradient()
        mask.point0 = CGPoint(x: 0, y: sharp.extent.height * height.lowerBound)
        mask.point1 = CGPoint(x: 0, y: sharp.extent.height * height.upperBound)
        mask.color0 = .white
        mask.color1 = .black
        let blend = CIFilter.blendWithMask()
        blend.inputImage = dim.outputImage
        blend.backgroundImage = sharp
        blend.maskImage = mask.outputImage
        guard let output = blend.outputImage,
              let result = CIContext(options: [.workingColorSpace: NSNull()]).createCGImage(output, from: sharp.extent)
        else { return card }
        return UIImage(cgImage: result, scale: card.scale, orientation: .up)
    }
}

#Preview("Landscape") {
    VStack {
        LandscapeFill(landscape: VineyardAtlas.shipped?.neutral.photo)
        LandscapeFill(landscape: VineyardAtlas.shipped?.neutral.photo, captionBlur: LandscapeFill.tallCaption)
    }
    .frame(width: 300, height: 340)
}
