import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

/// A scan already identifies the beverage. Use text here only as a landmark
/// inside the paper, never to identify it again or to keep the recognized text.
nonisolated enum HybridLabelExtractor {
    private static let renderer = CIContext(options: [.cacheIntermediates: false])

    @concurrent static func extract(
        from data: Data, traits: BottleArtwork.LabelTraits, bottleBox: CGRect? = nil
    ) async -> Data? {
        guard traits.unreadableLabel != true, traits.directPrint != true, !Task.isCancelled else { return nil }
        return autoreleasepool {
            guard let photo = uprightBottle(data, box: bottleBox),
                  min(photo.width, photo.height) >= 96 else { return nil }
            // The paper is looked for on a small copy and cut from the full one.
            let image = bottleBox == nil ? reduced(photo, to: 1600) : photo

            let rectangles = VNDetectRectanglesRequest()
            rectangles.maximumObservations = 12
            rectangles.minimumAspectRatio = 0.25
            rectangles.minimumSize = 0.1
            rectangles.quadratureTolerance = 25
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .fast
            text.usesLanguageCorrection = false
            text.minimumTextHeight = 0.008
            do {
                try VNImageRequestHandler(cgImage: image).perform([rectangles, text])
            } catch {
                return nil
            }
            guard !Task.isCancelled, let words = text.results,
                  let headline = words.map(\.boundingBox).max(by: { $0.width * $0.height < $1.width * $1.height })
            else { return nil }
            let candidates = (rectangles.results ?? []).compactMap { rectangle -> (VNRectangleObservation, CGFloat)? in
                let box = rectangle.boundingBox
                // Never substitute a small secondary neck band for the main label.
                guard traits.neckLabel == true || box.contains(CGPoint(x: headline.midX, y: headline.midY))
                else { return nil }
                // Vision can treat the photograph's own edge as a paper edge.
                // A wrap may reach the sides of a detector-provided bottle crop.
                guard box.minY > 0.02, box.maxY < 0.98,
                      bottleBox == nil
                        ? box.minX > 0.02 && box.maxX < 0.98 && abs(box.midX - 0.5) < 0.28
                        : abs(box.midX - 0.5) < 0.12 else { return nil }
                // A strongly tapered quadrilateral often traces the shoulder
                // and base of the bottle rather than the label.
                let left = rectangle.topLeft.y - rectangle.bottomLeft.y
                let right = rectangle.topRight.y - rectangle.bottomRight.y
                guard min(left, right) > 0.7 * max(left, right) else { return nil }
                if let height = traits.labelHeight, box.height < CGFloat(height) / 200 { return nil }
                // A close-up can fill the frame. Only a known bottle frame gives
                // the height percentages from the scan a reliable origin.
                if bottleBox != nil, let top = traits.labelTop, let height = traits.labelHeight {
                    let center = (CGFloat(top) + CGFloat(height) / 2) / 100
                    guard abs(1 - box.midY - center) < 0.12,
                          box.height < CGFloat(height) / 100 * 1.65 else { return nil }
                }
                let area = words.reduce(CGFloat.zero) { total, word in
                    let r = word.boundingBox
                    guard box.contains(CGPoint(x: r.midX, y: r.midY)), r.width >= box.width * 0.12 else {
                        return total
                    }
                    return total + r.width * r.height
                }
                guard area > box.width * box.height * 0.01 else { return nil }
                return (rectangle, area / sqrt(box.width * box.height))
            }
            guard let label = candidates.max(by: { $0.1 < $1.1 })?.0 else { return nil }
            return crop(photo, label: label, traits: traits, words: words)
        }
    }

    /// Apply EXIF before using the scanner's top-left normalized coordinates.
    private static func uprightBottle(_ data: Data, box: CGRect?) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: box == nil ? 4032 : 2560
              ] as CFDictionary) else { return nil }
        guard let box else { return image }
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let rect = box.applying(CGAffineTransform(scaleX: bounds.width, y: bounds.height))
        guard !rect.isEmpty, bounds.contains(rect) else { return nil }
        return image.cropping(to: rect.integral)
    }

    private static func reduced(_ image: CGImage, to side: CGFloat) -> CGImage {
        let scale = side / CGFloat(max(image.width, image.height))
        guard scale < 1 else { return image }
        let small = CIImage(cgImage: image).transformed(by: .init(scaleX: scale, y: scale))
        return renderer.createCGImage(small, from: small.extent.integral) ?? image
    }

    private static func crop(
        _ image: CGImage, label: VNRectangleObservation,
        traits: BottleArtwork.LabelTraits, words: [VNRecognizedTextObservation]
    ) -> Data? {
        func point(_ p: CGPoint) -> CIVector {
            CIVector(cgPoint: VNImagePointForNormalizedPoint(p, image.width, image.height))
        }
        let input = CIImage(cgImage: image)
        // Tangents to an oval make unreliable perspective corners. Center its
        // bounding box on the type instead and let the renderer mask the rim.
        if traits.shape == .oval {
            let box = label.boundingBox
            let lettering = words.map(\.boundingBox).filter {
                box.contains(CGPoint(x: $0.midX, y: $0.midY))
            }.reduce(CGRect.null) { $0.union($1) }
            let width = min(box.width, box.height * CGFloat(image.height) / CGFloat(image.width))
            let oval = CGRect(x: lettering.midX - width / 2, y: box.minY, width: width, height: box.height)
            let rect = VNImageRectForNormalizedRect(oval, image.width, image.height)
            guard input.extent.contains(rect) else { return nil }
            return encode(input.cropped(to: rect))
        }
        // The clavelin's tab rises above the horizontal sides of the paper.
        let rise = traits.bottleShape == .clavelin && traits.shape == .irregular ? label.boundingBox.height * 0.23 : 0
        let left = label.topLeft.applying(.init(translationX: 0, y: rise))
        let right = label.topRight.applying(.init(translationX: 0, y: rise))
        guard max(left.y, right.y) <= 1 else { return nil }
        let paper = input.applyingFilter("CIPerspectiveCorrection", parameters: [
            "inputTopLeft": point(left), "inputTopRight": point(right),
            "inputBottomLeft": point(label.bottomLeft), "inputBottomRight": point(label.bottomRight)
        ])
        return encode(paper)
    }

    private static func encode(_ paper: CIImage) -> Data? {
        let bounds = paper.extent
        guard min(bounds.width, bounds.height) >= 80, max(bounds.width, bounds.height) >= 128 else { return nil }
        func render(_ side: CGFloat) -> CGImage? {
            let scale = min(1, side / max(bounds.width, bounds.height))
            let scaled = paper.transformed(by: .init(scaleX: scale, y: scale))
            return renderer.createCGImage(scaled, from: scaled.extent)
        }
        // Sharpness is judged at one size, whatever the camera gave.
        guard let proof = render(512), isSharp(proof), let output = render(768) else { return nil }
        // A new JPEG has neither the original frame nor its EXIF location.
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(bytes, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, output, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? bytes as Data : nil
    }

    /// Test the interior only. A crisp outline around a blurred label is common
    /// on glossy bottles and should never qualify the photograph by itself.
    private static func isSharp(_ image: CGImage) -> Bool {
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h)
        return pixels.withUnsafeMutableBufferPointer { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            let dx = w / 8, dy = h / 8
            var sharp = 0
            for y in dy..<(h - dy) {
                for x in dx..<(w - dx) {
                    let i = y * w + x
                    let horizontal = Int(buffer[i - 1]) + Int(buffer[i + 1])
                    let vertical = Int(buffer[i - w]) + Int(buffer[i + w])
                    if abs(4 * Int(buffer[i]) - horizontal - vertical) >= 36 { sharp += 1 }
                }
            }
            return sharp * 100 >= (w - dx * 2) * (h - dy * 2)
        }
    }
}
